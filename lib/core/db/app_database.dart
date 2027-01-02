import 'package:lernapp/core/db/schema_v1.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

/// Thrown when database encryption requirements or key verification fail.
///
/// Never includes secret key material in [message].
class DatabaseSecurityException implements Exception {
  const DatabaseSecurityException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'DatabaseSecurityException: $message';
}

/// Port abstracting creation of native or in-memory SQLite/SQLCipher handles.
abstract interface class DatabaseFactoryPort {
  CommonDatabase openFile(String path);
  CommonDatabase openInMemory();
}

/// Production factory backed by `package:sqlite3` (`source: sqlcipher4` hook).
class NativeSqlite3DatabaseFactory implements DatabaseFactoryPort {
  const NativeSqlite3DatabaseFactory();

  @override
  CommonDatabase openFile(String path) => sqlite3.open(path);

  @override
  CommonDatabase openInMemory() => sqlite3.openInMemory();
}

/// Headless in-memory factory for pure logic tests without filesystem state.
class InMemoryDatabaseFactory implements DatabaseFactoryPort {
  const InMemoryDatabaseFactory();

  @override
  CommonDatabase openFile(String path) => sqlite3.openInMemory();

  @override
  CommonDatabase openInMemory() => sqlite3.openInMemory();
}

/// Managed SQLCipher/SQLite database wrapper enforcing foreign keys and encryption.
class AppDatabase {
  AppDatabase._({
    required CommonDatabase database,
    required this.path,
    required this.cipherVersion,
    required this.isEncrypted,
  }) : _db = database;

  final CommonDatabase _db;
  final String? path;
  final String cipherVersion;
  final bool isEncrypted;
  bool _closed = false;

  /// Exposes the underlying database handle for low-level schema/pragma checks.
  CommonDatabase get rawDb => _db;

  /// Whether [close] has already been called on this instance.
  bool get isClosed => _closed;

  /// Opens a database, enforces SQLCipher when [requireEncryption] is true,
  /// enables `PRAGMA foreign_keys = ON;`, and applies [SchemaV1].
  static AppDatabase open({
    String? path,
    String? encryptionKey,
    bool requireEncryption = true,
    DatabaseFactoryPort? factory,
    bool inMemory = false,
  }) {
    if (requireEncryption && (encryptionKey == null || encryptionKey.isEmpty)) {
      throw const DatabaseSecurityException(
        'Encryption key must not be empty when requireEncryption is true.',
      );
    }

    if (!inMemory && (path == null || path.isEmpty)) {
      throw ArgumentError('Database path is required when inMemory is false.');
    }

    final DatabaseFactoryPort resolvedFactory =
        factory ?? const NativeSqlite3DatabaseFactory();
    final CommonDatabase rawDb =
        inMemory ? resolvedFactory.openInMemory() : resolvedFactory.openFile(path!);

    String detectedCipherVersion = '';
    try {
      if (requireEncryption) {
        final String escapedKey = encryptionKey!.replaceAll("'", "''");
        rawDb.execute("PRAGMA key = '$escapedKey';");

        final ResultSet cipherRows = rawDb.select('PRAGMA cipher_version;');
        final String versionText = cipherRows.isEmpty
            ? ''
            : (cipherRows.first.values.first?.toString().trim() ?? '');
        if (versionText.isEmpty) {
          throw const DatabaseSecurityException(
            'SQLCipher is not active (PRAGMA cipher_version returned empty).',
          );
        }
        detectedCipherVersion = versionText;

        try {
          rawDb.select('SELECT count(*) FROM sqlite_master;');
        } on SqliteException catch (e) {
          throw DatabaseSecurityException(
            'Failed to unlock encrypted database (wrong key or corrupted file).',
            cause: e,
          );
        }
      }

      rawDb.execute('PRAGMA foreign_keys = ON;');
      final ResultSet fkRows = rawDb.select('PRAGMA foreign_keys;');
      final Object? fkValue =
          fkRows.isEmpty ? null : fkRows.first.values.first;
      if (fkValue != 1) {
        throw const DatabaseSecurityException(
          'Failed to enable PRAGMA foreign_keys = ON.',
        );
      }

      SchemaV1.apply(rawDb);
    } catch (_) {
      rawDb.close();
      rethrow;
    }

    return AppDatabase._(
      database: rawDb,
      path: inMemory ? null : path,
      cipherVersion: detectedCipherVersion,
      isEncrypted: requireEncryption,
    );
  }

  /// Executes a SQL statement with optional bound parameters.
  void execute(String sql, [List<Object?> parameters = const <Object?>[]]) {
    _db.execute(sql, parameters);
  }

  /// Executes a SQL query and returns all rows.
  ResultSet select(String sql, [List<Object?> parameters = const <Object?>[]]) {
    return _db.select(sql, parameters);
  }

  /// Runs [action] inside an immediate atomic transaction.
  ///
  /// If [action] throws, the transaction is rolled back and the original
  /// error is rethrown.
  T runInTransaction<T>(T Function() action) {
    _db.execute('BEGIN IMMEDIATE;');
    try {
      final T result = action();
      _db.execute('COMMIT;');
      return result;
    } catch (_) {
      // SQLite ends the transaction on its own after some errors, such as
      // SQLITE_FULL. A second ROLLBACK would then replace the original error.
      if (!_db.autocommit) {
        _db.execute('ROLLBACK;');
      }
      rethrow;
    }
  }

  /// Closes the database handle idempotently.
  void close() {
    if (_closed) return;
    _closed = true;
    _db.close();
  }
}
