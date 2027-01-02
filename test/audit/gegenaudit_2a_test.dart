import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/fsrs/fsrs6_math.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:lernapp/core/sync/event_replay_engine.dart';
import 'package:path/path.dart' as p;

/// Reproductions for the findings of the counter-audit 2A of steps 01–06
/// (commit d5ad73e).
///
/// 2A-M1: the snapshot rotation deletes the newest snapshot after the clock
/// jumped (SPEC_V4.md Teil 6.2).
/// 2A-N1: a byte outside UTF-8 escapes the restore as `FileSystemException`
/// instead of `BackupVerificationException` (SPEC_V4.md Teil 6.2).
/// 2A-N2: a passphrase backup restored into standard mode keeps the user
/// passphrase as database key (SPEC_V4.md Teil 0.2 Nr. 2).
/// 2A-N3: `runInTransaction` replaces the original error when SQLite already
/// rolled back (atomic writes, SPEC_V4.md Teil 7.2 `IT-05`).
/// 2A-N4: `ReviewEvent.hashCode` disagrees with `==` when only the metadata
/// key order differs (Dart contract for `==` and `hashCode`).
/// 2A-N7: no test failed when the manifest hash check or the `deviceId`
/// tie-break was removed (fault injection M14 and M09).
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

  void insertDomain(AppDatabase db, String domainId) {
    db.execute(
      '''
      INSERT INTO domains (domain_id, title, description, language_code, version, created_at_utc, updated_at_utc)
      VALUES (?, 'Titel', 'Text', 'es', '1.0.0', ?, ?);
      ''',
      <Object?>[domainId, t0, t0],
    );
  }

  void createDatabase(AppZones zones, String key, String marker) {
    final AppDatabase db =
        AppDatabase.open(path: zones.databasePath, encryptionKey: key);
    try {
      insertDomain(db, marker);
    } finally {
      db.close();
    }
  }

  /// Returns the stored marker, or `null` if [key] cannot open the database.
  String? readMarker(AppZones zones, String key) {
    try {
      final AppDatabase db =
          AppDatabase.open(path: zones.databasePath, encryptionKey: key);
      try {
        return db.select('SELECT domain_id FROM domains;').single['domain_id']
            as String?;
      } finally {
        db.close();
      }
    } on DatabaseSecurityException {
      return null;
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

  group('2A-N2 standard mode keeps a random DEK after restoring a passphrase backup', () {
    test('2A-N2 the keyring holds a fresh DEK that opens the database and the passphrase does not', () async {
      const String usbPassphrase = 'usb-passphrase';
      final AppZones usb = makeZones('usb', portable: true);
      createDatabase(usb, usbPassphrase, 'usb_data');
      final String backupPath = p.join(root.path, 'usb.lernbackup');
      await backupService.exportBackup(
        zones: usb,
        keyringStore: InMemoryKeyringStore(),
        passphrase: backupPassphrase,
        outputPath: backupPath,
        databasePassphrase: usbPassphrase,
      );

      final AppZones installed = makeZones('installed');
      final InMemoryKeyringStore keyring = InMemoryKeyringStore();
      await backupService.restoreBackup(
        backupPath: backupPath,
        passphrase: backupPassphrase,
        zones: installed,
        keyringStore: keyring,
        databasePassphrase: usbPassphrase,
      );

      final String? dek = await keyring.read(KeyringKeys.databaseKey);
      expect(dek, isNot(usbPassphrase));
      expect(dek, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(readMarker(installed, dek!), 'usb_data');
      expect(readMarker(installed, usbPassphrase), isNull);
    });
  });

  group('2A-N3 runInTransaction keeps the original error', () {
    AppDatabase openDatabase() {
      final AppDatabase db = AppDatabase.open(
        path: makeZones('tx').databasePath,
        encryptionKey: 'tx-key',
      );
      addTearDown(db.close);
      return db;
    }

    int domainCount(AppDatabase db) =>
        db.select('SELECT count(*) AS n FROM domains;').single['n'] as int;

    test('2A-N3 the original error survives when SQLite already rolled back', () {
      final AppDatabase db = openDatabase();
      expect(
        () => db.runInTransaction<void>(() {
          insertDomain(db, 'dom_lost');
          // SQLite ends a transaction on its own after errors such as
          // SQLITE_FULL. An explicit ROLLBACK stands in for that here.
          db.execute('ROLLBACK;');
          throw StateError('original error');
        }),
        throwsA(isA<StateError>()),
      );
      expect(domainCount(db), 0);

      db.runInTransaction<void>(() => insertDomain(db, 'dom_after'));
      expect(domainCount(db), 1);
    });

    test('2A-N3 a failing action still rolls back its own writes', () {
      final AppDatabase db = openDatabase();
      expect(
        () => db.runInTransaction<void>(() {
          insertDomain(db, 'dom_rolled_back');
          throw StateError('action failed');
        }),
        throwsA(isA<StateError>()),
      );
      expect(domainCount(db), 0);
    });
  });

  group('2A-N4 ReviewEvent.hashCode agrees with ==', () {
    ReviewEvent event(Map<String, Object?> metadata) => ReviewEvent(
          eventId: 'evt_1',
          chunkId: 'chk_1',
          deviceId: 'dev_a',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          paramSetId: fsrs6DefaultParamSetId,
          rawTimestampUtc: t0,
          timestampUtc: t0,
          metadata: metadata,
        );

    test('2A-N4 events whose metadata differs only in key order have the same hashCode', () {
      final ReviewEvent a = event(<String, Object?>{'source': 'sync', 'attempt': 2});
      final ReviewEvent b = event(<String, Object?>{'attempt': 2, 'source': 'sync'});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(<ReviewEvent>{a, b}, hasLength(1));
    });

    test('2A-N4 events with the metadata values 1 and 1.0 have the same hashCode', () {
      final ReviewEvent a = event(<String, Object?>{'weight': 1});
      final ReviewEvent b = event(<String, Object?>{'weight': 1.0});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('2A-N7 tests for checks no other test covered', () {
    test('2A-N7 an extra manifest field without a matching manifest_sha256 is rejected', () async {
      final String backupPath = await exportStandardBackup();
      // Only the manifest hash covers this field: it is neither part of the
      // AAD nor of the payload hash.
      final Map<String, Object?> archive =
          (jsonDecode(File(backupPath).readAsStringSync()) as Map<Object?, Object?>)
              .cast<String, Object?>();
      (archive['manifest']! as Map<Object?, Object?>)['comment'] = 'slipped in';
      File(backupPath).writeAsStringSync(jsonEncode(archive));

      expect(
        await restoreError(backupPath),
        isA<BackupVerificationException>().having(
          (BackupVerificationException e) => e.message,
          'message',
          contains('manifest SHA-256'),
        ),
      );
    });

    test('2A-N7 in the same second deviceId decides before eventId (SPEC_V4.md Teil 1.3)', () {
      ReviewEvent recall(String eventId, String deviceId, int ts, int rating) =>
          ReviewEvent(
            eventId: eventId,
            chunkId: 'chk_1',
            deviceId: deviceId,
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.passed,
            fsrsRating: rating,
            paramSetId: fsrs6DefaultParamSetId,
            rawTimestampUtc: ts,
            timestampUtc: ts,
          );

      const int learned = t0 + 600;
      const int tie = learned + 5 * 86400;
      final List<ReviewEvent> events = <ReviewEvent>[
        ReviewEvent(
          eventId: 'evt_intro',
          chunkId: 'chk_1',
          deviceId: 'dev_a',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          paramSetId: fsrs6DefaultParamSetId,
          rawTimestampUtc: t0,
          timestampUtc: t0,
        ),
        recall('evt_step', 'dev_a', learned, FsrsRating.good),
        // The eventId order is the reverse of the deviceId order on purpose.
        recall('evt_z', 'dev_a', tie, FsrsRating.again),
        recall('evt_a', 'dev_b', tie, FsrsRating.easy),
      ];

      final UserProgressState state = const EventReplayEngine().replayFullChunk(
        events: events.reversed.toList(),
        paramSetMap: <String, FsrsParameterSet>{
          fsrs6DefaultParamSetId: FsrsParameterSet.defaultV1,
        },
        targetRetention: 0.90,
        chunkStatus: 'active',
        storedState: null,
      );

      // dev_a (Again) comes before dev_b (Easy), so Easy is applied last.
      expect(state.lastEventId, 'evt_a');
      expect(state.nextReviewUtc! - tie, greaterThanOrEqualTo(86400));
    });
  });
}
