import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:path/path.dart' as p;

/// Reproductions for the findings of the counter-audit 2A of steps 01–06
/// (commit d5ad73e).
///
/// 2A-M1: the snapshot rotation deletes the newest snapshot after the clock
/// jumped (SPEC_V4.md Teil 6.2).
/// 2A-N1: a byte outside UTF-8 escapes the restore as `FileSystemException`
/// instead of `BackupVerificationException` (SPEC_V4.md Teil 6.2).
void main() {
  const int t0 = 1700000000;
  const String backupPassphrase = 'backup-passphrase';

  late Directory root;
  final BackupService backupService = BackupService(
    kdfConfig: Argon2idConfig.fastForTests,
    nowUtcSeconds: () => t0,
  );

  setUp(() => root = Directory.systemTemp.createTempSync('lernapp_gegenaudit_2a_'));
  tearDown(() => root.deleteSync(recursive: true));

  AppZones makeZones(String name, {bool portable = false}) {
    final String zone2 = p.join(root.path, name, 'cache');
    final String zone3 = p.join(root.path, name, 'userdata');
    Directory(zone2).createSync(recursive: true);
    Directory(zone3).createSync(recursive: true);
    return AppZones(
      zone1AppDir: p.join(root.path, name, 'bin'),
      zone2CacheDir: zone2,
      zone3UserDataDir: zone3,
      databasePath: p.join(zone3, 'lernapp.db'),
      backupsDir: p.join(zone3, 'backups'),
      isPortable: portable,
      requiresPassphraseUnlock: portable,
    );
  }

  void createDatabase(AppZones zones, String key, String marker) {
    final AppDatabase db =
        AppDatabase.open(path: zones.databasePath, encryptionKey: key);
    try {
      db.execute(
        '''
        INSERT INTO domains (domain_id, title, description, language_code, version, created_at_utc, updated_at_utc)
        VALUES (?, 'Titel', 'Text', 'es', '1.0.0', ?, ?);
        ''',
        <Object?>[marker, t0, t0],
      );
    } finally {
      db.close();
    }
  }

  Future<String> exportStandardBackup() async {
    final AppZones source = makeZones('source');
    createDatabase(source, 'source-dek', 'source_data');
    final InMemoryKeyringStore keyring = InMemoryKeyringStore();
    await keyring.write(KeyringKeys.databaseKey, 'source-dek');
    final String path = p.join(root.path, 'standard.lernbackup');
    await backupService.exportBackup(
      zones: source,
      keyringStore: keyring,
      passphrase: backupPassphrase,
      outputPath: path,
    );
    return path;
  }

  /// Restores [backupPath] into a fresh standard install and returns what the
  /// restore threw, or `null` if it succeeded.
  Future<Object?> restoreError(String backupPath) async {
    try {
      await backupService.restoreBackup(
        backupPath: backupPath,
        passphrase: backupPassphrase,
        zones: makeZones('target'),
        keyringStore: InMemoryKeyringStore(),
      );
    } catch (e) {
      return e;
    }
    return null;
  }

  Future<String> sha256Hex(List<int> bytes) async {
    final Hash hash = await Sha256().hash(bytes);
    return hash.bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  group('2A-M1 the rotation keeps the newest pre-update snapshot', () {
    /// Takes five snapshots at [earlier] + 1..5, then one at [later] with the
    /// database content 6, and returns that last snapshot.
    Future<File> snapshotAfterClockJump(
      AppZones zones, {
      required int earlier,
      required int later,
    }) async {
      final File dbFile = File(zones.databasePath);
      for (int i = 1; i <= 5; i++) {
        dbFile.writeAsBytesSync(<int>[i]);
        await backupService.createPreUpdateSnapshot(
          zones: zones,
          timestampUtc: earlier + i,
        );
      }
      dbFile.writeAsBytesSync(<int>[6]);
      return backupService.createPreUpdateSnapshot(
        zones: zones,
        timestampUtc: later,
      );
    }

    void expectNewestKept(AppZones zones, File newest) {
      expect(newest.existsSync(), isTrue);
      expect(newest.readAsBytesSync(), <int>[6]);
      final List<File> snapshots = backupService.listPreUpdateSnapshots(zones);
      expect(
        snapshots.map((File f) => f.readAsBytesSync().single).toList(),
        <int>[2, 3, 4, 5, 6],
      );
      expect(snapshots.last.path, newest.path);
    }

    test('2A-M1 a snapshot taken after the clock was set back survives the rotation', () async {
      final AppZones zones = makeZones('clock_back');
      // The clock ran an hour ahead while the first five snapshots were taken.
      final File newest =
          await snapshotAfterClockJump(zones, earlier: t0 + 3600, later: t0);
      expectNewestKept(zones, newest);
    });

    test('2A-M1 a snapshot taken after the clock jumped from 1970 to today survives the rotation', () async {
      final AppZones zones = makeZones('clock_1970');
      // A dead clock battery starts the device in 1970. The timestamps of the
      // first five snapshots have four digits, today has ten.
      final File newest =
          await snapshotAfterClockJump(zones, earlier: 3600, later: t0);
      expectNewestKept(zones, newest);
    });
  });

  group('2A-N1 manipulated backup bytes fail with BackupVerificationException', () {
    Future<String> backupWithMiddleByte(int Function(int current) replace) async {
      final String backupPath = await exportStandardBackup();
      final Uint8List bytes = File(backupPath).readAsBytesSync();
      final int index = bytes.length ~/ 2;
      bytes[index] = replace(bytes[index]);
      File(backupPath).writeAsBytesSync(bytes);
      return backupPath;
    }

    test('2A-N1 a byte outside UTF-8 is rejected with BackupVerificationException', () async {
      final String backupPath = await backupWithMiddleByte((_) => 0xFF);
      expect(await restoreError(backupPath), isA<BackupVerificationException>());
    });

    test('2A-N1 a changed ASCII byte is rejected with BackupVerificationException', () async {
      final String backupPath = await backupWithMiddleByte(
        (int current) => current == 0x41 ? 0x42 : 0x41,
      );
      expect(await restoreError(backupPath), isA<BackupVerificationException>());
    });

    test('2A-N1 a short nonce and salt behind a recomputed manifest hash are rejected with BackupVerificationException', () async {
      final String backupPath = await exportStandardBackup();
      final Map<String, Object?> archive =
          (jsonDecode(File(backupPath).readAsStringSync()) as Map<Object?, Object?>)
              .cast<String, Object?>();
      final Map<String, Object?> manifest =
          (archive['manifest']! as Map<Object?, Object?>).cast<String, Object?>()
            ..['nonce_b64'] = base64Encode(List<int>.filled(8, 7))
            ..['salt_b64'] = base64Encode(List<int>.filled(4, 3))
            ..remove('manifest_sha256');
      final List<String> keys = manifest.keys.toList()..sort();
      manifest['manifest_sha256'] = await sha256Hex(
        utf8.encode(jsonEncode(<String, Object?>{for (final String k in keys) k: manifest[k]})),
      );
      archive['manifest'] = manifest;
      File(backupPath).writeAsStringSync(jsonEncode(archive));

      expect(await restoreError(backupPath), isA<BackupVerificationException>());
    });
  });
}
