import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:path/path.dart' as p;

/// Thrown when `.lernbackup` creation, integrity verification, or decryption fails.
///
/// Never contains passphrases, DEKs, or secret plaintext.
class BackupVerificationException implements Exception {
  const BackupVerificationException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'BackupVerificationException: $message';
}

/// Argon2id key derivation parameters persisted inside backup manifests.
class Argon2idConfig {
  const Argon2idConfig({
    required this.memoryKiB,
    required this.iterations,
    required this.parallelism,
    required this.hashLength,
  });

  /// OWASP baseline recommendation (19 MiB, 2 iterations, 1 lane, 256-bit key).
  static const Argon2idConfig owaspDefault = Argon2idConfig(
    memoryKiB: 19456,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
  );

  /// Lightweight preset strictly for fast headless unit tests.
  static const Argon2idConfig fastForTests = Argon2idConfig(
    memoryKiB: 1024,
    iterations: 1,
    parallelism: 1,
    hashLength: 32,
  );

  final int memoryKiB;
  final int iterations;
  final int parallelism;
  final int hashLength;
}

/// Portable Argon2id + AES-256-GCM + SHA-256 manifest backup service and snapshot rotator.
class BackupService {
  BackupService({
    this.kdfConfig = Argon2idConfig.owaspDefault,
    int Function()? nowUtcSeconds,
  }) : _nowUtcSeconds = nowUtcSeconds ?? _defaultNowUtcSeconds;

  static const int _formatVersion = 1;
  static const int _saltLengthBytes = 16;
  static const int _nonceLengthBytes = 12;
  static const int _minMemoryKiB = 64;
  static const int _maxMemoryKiB = 524288;
  static const int _minIterations = 1;
  static const int _maxIterations = 20;
  static const int _minParallelism = 1;
  static const int _maxParallelism = 8;

  static final RegExp _snapshotPattern =
      RegExp(r'^pre_update_(\d+)_(\d{3})\.db\.bak$');

  final Argon2idConfig kdfConfig;
  final int Function() _nowUtcSeconds;

  /// Exports the encrypted database and optional DEK into a portable `.lernbackup` file.
  Future<File> exportBackup({
    required AppZones zones,
    required KeyringStore keyringStore,
    required String passphrase,
    required String outputPath,
    AppDatabase? activeDatabase,
    int? createdAtUtc,
  }) async {
    if (passphrase.isEmpty) {
      throw const BackupVerificationException(
        'Backup passphrase must not be empty.',
      );
    }

    if (activeDatabase != null && !activeDatabase.isClosed) {
      activeDatabase.execute('PRAGMA wal_checkpoint(TRUNCATE);');
    }

    final File dbFile = File(zones.databasePath);
    if (!dbFile.existsSync()) {
      throw BackupVerificationException(
        'Database file not found for backup export: ${zones.databasePath}',
      );
    }

    final Uint8List dbBytes = await dbFile.readAsBytes();
    final String? databaseKey = await keyringStore.read(KeyringKeys.databaseKey);
    final List<int> innerPayload = utf8.encode(
      jsonEncode(<String, Object?>{
        'db_bytes_b64': base64Encode(dbBytes),
        'database_key': databaseKey,
      }),
    );

    final List<int> salt = _randomBytes(_saltLengthBytes);
    final List<int> nonce = _randomBytes(_nonceLengthBytes);
    final int resolvedCreatedAtUtc = createdAtUtc ?? _nowUtcSeconds();

    final Map<String, Object?> aadMetadata = <String, Object?>{
      'format_version': _formatVersion,
      'created_at_utc': resolvedCreatedAtUtc,
      'kdf': 'argon2id',
      'kdf_memory_kib': kdfConfig.memoryKiB,
      'kdf_iterations': kdfConfig.iterations,
      'kdf_parallelism': kdfConfig.parallelism,
      'cipher': 'aes-256-gcm',
      'salt_b64': base64Encode(salt),
      'nonce_b64': base64Encode(nonce),
    };
    final List<int> aadBytes = _canonicalJsonBytes(aadMetadata);

    final SecretKey derivedKey = await _deriveKey(
      passphrase: passphrase,
      salt: salt,
      memoryKiB: kdfConfig.memoryKiB,
      iterations: kdfConfig.iterations,
      parallelism: kdfConfig.parallelism,
      hashLength: kdfConfig.hashLength,
    );

    final AesGcm cipher = AesGcm.with256bits();
    final SecretBox box = await cipher.encrypt(
      innerPayload,
      secretKey: derivedKey,
      nonce: nonce,
      aad: aadBytes,
    );

    final String payloadSha256 = await _sha256Hex(box.cipherText);
    final Map<String, Object?> manifestWithoutHash = <String, Object?>{
      ...aadMetadata,
      'mac_b64': base64Encode(box.mac.bytes),
      'payload_sha256': payloadSha256,
    };
    final String manifestSha256 =
        await _sha256Hex(_canonicalJsonBytes(manifestWithoutHash));
    final Map<String, Object?> manifest = <String, Object?>{
      ...manifestWithoutHash,
      'manifest_sha256': manifestSha256,
    };

    final String archiveJson = jsonEncode(<String, Object?>{
      'manifest': manifest,
      'ciphertext_b64': base64Encode(box.cipherText),
    });

    final File outputFile = File(outputPath);
    outputFile.parent.createSync(recursive: true);
    final File tempFile = File('$outputPath.tmp');
    await tempFile.writeAsString(archiveJson, flush: true);
    return tempFile.rename(outputPath);
  }

  /// Verifies manifest/checksum/AEAD integrity and restores DB and DEK from `.lernbackup`.
  Future<void> restoreBackup({
    required String backupPath,
    required String passphrase,
    required AppZones zones,
    required KeyringStore keyringStore,
    AppDatabase? activeDatabase,
  }) async {
    if (passphrase.isEmpty) {
      throw const BackupVerificationException(
        'Backup passphrase must not be empty.',
      );
    }

    final File backupFile = File(backupPath);
    if (!backupFile.existsSync()) {
      throw BackupVerificationException('Backup file not found: $backupPath');
    }

    final Map<String, Object?> root;
    try {
      final Object? decoded = jsonDecode(await backupFile.readAsString());
      if (decoded is! Map<Object?, Object?>) {
        throw const FormatException('Root backup structure must be a JSON object.');
      }
      root = decoded.cast<String, Object?>();
    } on FormatException catch (e) {
      throw BackupVerificationException('Malformed backup JSON.', cause: e);
    }

    final Object? rawManifest = root['manifest'];
    final Object? rawCiphertextB64 = root['ciphertext_b64'];
    if (rawManifest is! Map<Object?, Object?> || rawCiphertextB64 is! String) {
      throw const BackupVerificationException(
        'Backup archive is missing manifest or ciphertext.',
      );
    }

    final Map<String, Object?> manifest = rawManifest.cast<String, Object?>();
    final Object? version = manifest['format_version'];
    final Object? createdAtUtc = manifest['created_at_utc'];
    final Object? kdf = manifest['kdf'];
    final Object? memoryKiB = manifest['kdf_memory_kib'];
    final Object? iterations = manifest['kdf_iterations'];
    final Object? parallelism = manifest['kdf_parallelism'];
    final Object? cipherName = manifest['cipher'];
    final Object? saltB64 = manifest['salt_b64'];
    final Object? nonceB64 = manifest['nonce_b64'];
    final Object? macB64 = manifest['mac_b64'];
    final Object? expectedPayloadSha = manifest['payload_sha256'];
    final Object? expectedManifestSha = manifest['manifest_sha256'];

    if (version != _formatVersion ||
        createdAtUtc is! int ||
        kdf != 'argon2id' ||
        memoryKiB is! int ||
        iterations is! int ||
        parallelism is! int ||
        cipherName != 'aes-256-gcm' ||
        saltB64 is! String ||
        nonceB64 is! String ||
        macB64 is! String ||
        expectedPayloadSha is! String ||
        expectedManifestSha is! String) {
      throw const BackupVerificationException(
        'Backup manifest contains missing or unsupported metadata.',
      );
    }

    if (memoryKiB < _minMemoryKiB ||
        memoryKiB > _maxMemoryKiB ||
        iterations < _minIterations ||
        iterations > _maxIterations ||
        parallelism < _minParallelism ||
        parallelism > _maxParallelism) {
      throw const BackupVerificationException(
        'Backup KDF parameters are outside safe bounds.',
      );
    }

    final Map<String, Object?> manifestWithoutHash =
        Map<String, Object?>.from(manifest)..remove('manifest_sha256');
    final String actualManifestSha =
        await _sha256Hex(_canonicalJsonBytes(manifestWithoutHash));
    if (!_constantTimeEquals(
      utf8.encode(actualManifestSha),
      utf8.encode(expectedManifestSha),
    )) {
      throw const BackupVerificationException(
        'Backup manifest SHA-256 verification failed.',
      );
    }

    final Uint8List cipherBytes;
    final Uint8List saltBytes;
    final Uint8List nonceBytes;
    final Uint8List macBytes;
    try {
      cipherBytes = base64Decode(rawCiphertextB64);
      saltBytes = base64Decode(saltB64);
      nonceBytes = base64Decode(nonceB64);
      macBytes = base64Decode(macB64);
    } on FormatException catch (e) {
      throw BackupVerificationException('Invalid base64 encoding in backup.', cause: e);
    }

    final String actualPayloadSha = await _sha256Hex(cipherBytes);
    if (!_constantTimeEquals(
      utf8.encode(actualPayloadSha),
      utf8.encode(expectedPayloadSha),
    )) {
      throw const BackupVerificationException(
        'Backup payload SHA-256 verification failed.',
      );
    }

    final Map<String, Object?> aadMetadata = <String, Object?>{
      'format_version': version,
      'created_at_utc': createdAtUtc,
      'kdf': kdf,
      'kdf_memory_kib': memoryKiB,
      'kdf_iterations': iterations,
      'kdf_parallelism': parallelism,
      'cipher': cipherName,
      'salt_b64': saltB64,
      'nonce_b64': nonceB64,
    };
    final List<int> aadBytes = _canonicalJsonBytes(aadMetadata);

    final SecretKey derivedKey = await _deriveKey(
      passphrase: passphrase,
      salt: saltBytes,
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: 32,
    );

    final List<int> decryptedBytes;
    try {
      final AesGcm cipher = AesGcm.with256bits();
      decryptedBytes = await cipher.decrypt(
        SecretBox(cipherBytes, nonce: nonceBytes, mac: Mac(macBytes)),
        secretKey: derivedKey,
        aad: aadBytes,
      );
    } on SecretBoxAuthenticationError catch (e) {
      throw BackupVerificationException(
        'Backup decryption failed (wrong passphrase or authenticated data mismatch).',
        cause: e,
      );
    }

    final Map<String, Object?> inner;
    final Uint8List restoredDbBytes;
    final String? restoredKey;
    try {
      final Object? parsed = jsonDecode(utf8.decode(decryptedBytes));
      if (parsed is! Map<Object?, Object?>) {
        throw const FormatException('Inner payload must be a JSON object.');
      }
      inner = parsed.cast<String, Object?>();
      final Object? dbB64 = inner['db_bytes_b64'];
      final Object? keyRaw = inner['database_key'];
      if (dbB64 is! String || (keyRaw != null && keyRaw is! String)) {
        throw const FormatException('Inner payload fields have invalid types.');
      }
      restoredDbBytes = base64Decode(dbB64);
      restoredKey = keyRaw as String?;
    } on FormatException catch (e) {
      throw BackupVerificationException('Corrupted decrypted backup payload.', cause: e);
    }

    if (activeDatabase != null && !activeDatabase.isClosed) {
      activeDatabase.close();
    }

    Directory(zones.zone3UserDataDir).createSync(recursive: true);
    for (final String suffix in <String>['-wal', '-shm', '-journal']) {
      final File sidecar = File('${zones.databasePath}$suffix');
      if (sidecar.existsSync()) {
        sidecar.deleteSync();
      }
    }

    final File tempDbFile = File('${zones.databasePath}.restore.tmp');
    await tempDbFile.writeAsBytes(restoredDbBytes, flush: true);
    await tempDbFile.rename(zones.databasePath);

    if (restoredKey != null && restoredKey.isNotEmpty) {
      await keyringStore.write(KeyringKeys.databaseKey, restoredKey);
    }
  }

  /// Creates a pre-update snapshot in `backups/` and keeps at most [maxSnapshots].
  Future<File> createPreUpdateSnapshot({
    required AppZones zones,
    int? timestampUtc,
    int maxSnapshots = 5,
  }) async {
    if (maxSnapshots <= 0) {
      throw ArgumentError.value(maxSnapshots, 'maxSnapshots', 'Must be positive.');
    }

    final File dbFile = File(zones.databasePath);
    if (!dbFile.existsSync()) {
      throw BackupVerificationException(
        'Cannot snapshot missing database file: ${zones.databasePath}',
      );
    }

    final Directory backupsDir = Directory(zones.backupsDir);
    backupsDir.createSync(recursive: true);

    final int ts = timestampUtc ?? _nowUtcSeconds();
    int nextSeq = 1;
    for (final File existing in listPreUpdateSnapshots(zones)) {
      final Match? match = _snapshotPattern.firstMatch(p.basename(existing.path));
      if (match != null && int.parse(match.group(1)!) == ts) {
        final int seq = int.parse(match.group(2)!);
        if (seq >= nextSeq) {
          nextSeq = seq + 1;
        }
      }
    }

    final String seqText = nextSeq.toString().padLeft(3, '0');
    final String snapshotPath =
        p.join(zones.backupsDir, 'pre_update_${ts}_$seqText.db.bak');
    final File snapshot = await dbFile.copy(snapshotPath);

    final List<File> allSnapshots = listPreUpdateSnapshots(zones);
    final int excessCount = allSnapshots.length - maxSnapshots;
    for (int i = 0; i < excessCount; i++) {
      allSnapshots[i].deleteSync();
    }

    return snapshot;
  }

  /// Lists pre-update snapshots sorted from oldest to newest.
  List<File> listPreUpdateSnapshots(AppZones zones) {
    final Directory backupsDir = Directory(zones.backupsDir);
    if (!backupsDir.existsSync()) return const <File>[];

    final List<File> files = backupsDir
        .listSync()
        .whereType<File>()
        .where((File f) => _snapshotPattern.hasMatch(p.basename(f.path)))
        .toList();
    files.sort(
      (File a, File b) => p.basename(a.path).compareTo(p.basename(b.path)),
    );
    return files;
  }

  Future<SecretKey> _deriveKey({
    required String passphrase,
    required List<int> salt,
    required int memoryKiB,
    required int iterations,
    required int parallelism,
    required int hashLength,
  }) {
    final Argon2id argon2id = Argon2id(
      memory: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: hashLength,
    );
    return argon2id.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
  }

  static List<int> _randomBytes(int length) {
    final Random random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  static List<int> _canonicalJsonBytes(Map<String, Object?> map) {
    final List<String> keys = map.keys.toList()..sort();
    final Map<String, Object?> sorted = <String, Object?>{
      for (final String key in keys) key: map[key],
    };
    return utf8.encode(jsonEncode(sorted));
  }

  static Future<String> _sha256Hex(List<int> bytes) async {
    final Hash hash = await Sha256().hash(bytes);
    return hash.bytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static int _defaultNowUtcSeconds() =>
      DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
}
