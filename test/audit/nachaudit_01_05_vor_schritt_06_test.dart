import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/db/content_upserter.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:lernapp/core/security/wipe_service.dart';
import 'package:lernapp/core/sync/event_replay_engine.dart';
import 'package:path/path.dart' as p;

/// Reproductions for HOCH-1, HOCH-2 and MITTEL-1..3 (audit of commit 20cb814).
///
/// Every test describes the required behavior, so each one fails on 20cb814.
/// Where several fixes are valid, a clean rejection is accepted as well.
void main() {
  const int t0 = 1700000000;
  const String hostDek = 'host-dek';
  const String usbPassphrase = 'usb-passphrase';
  const String backupPassphrase = 'backup-passphrase';

  late Directory root;
  final BackupService backupService = BackupService(
    kdfConfig: Argon2idConfig.fastForTests,
    nowUtcSeconds: () => t0,
  );

  setUp(() => root = Directory.systemTemp.createTempSync('lernapp_nachaudit_'));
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

  /// Returns the stored marker, or `null` if [key] cannot open the database.
  String? readMarker(AppZones zones, String? key) {
    if (key == null || !File(zones.databasePath).existsSync()) return null;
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

  Future<InMemoryKeyringStore> keyringWith(String databaseKey) async {
    final InMemoryKeyringStore store = InMemoryKeyringStore();
    await store.write(KeyringKeys.databaseKey, databaseKey);
    return store;
  }

  group('HOCH-1 portable export', () {
    test('HOCH-1 a portable backup is restorable even if the host keyring holds a foreign DEK', () async {
      final InMemoryKeyringStore hostKeyring = await keyringWith(hostDek);
      final AppZones usb = makeZones('usb', portable: true);
      createDatabase(usb, usbPassphrase, 'usb_data');

      final String backupPath = p.join(root.path, 'usb.lernbackup');
      try {
        await backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: backupPath,
        );
      } on BackupVerificationException {
        // Refusing the export is fine, reporting success for a dead backup is not.
        expect(File(backupPath).existsSync(), isFalse);
        return;
      }

      final AppZones target = makeZones('usb_new', portable: true);
      await backupService.restoreBackup(
        backupPath: backupPath,
        passphrase: backupPassphrase,
        zones: target,
        keyringStore: InMemoryKeyringStore(),
        databasePassphrase: usbPassphrase,
      );
      expect(readMarker(target, usbPassphrase), 'usb_data');
    });
  });

  group('HOCH-2 portable mode leaves the host keyring alone', () {
    Future<String> exportStandardBackup() async {
      final AppZones source = makeZones('other_pc');
      createDatabase(source, 'other-dek', 'other_data');
      final String path = p.join(root.path, 'standard.lernbackup');
      await backupService.exportBackup(
        zones: source,
        keyringStore: await keyringWith('other-dek'),
        passphrase: backupPassphrase,
        outputPath: path,
      );
      return path;
    }

    test('HOCH-2 restoring into a portable install keeps the DEK of the installed app', () async {
      final InMemoryKeyringStore hostKeyring = await keyringWith(hostDek);
      final AppZones installed = makeZones('installed');
      createDatabase(installed, hostDek, 'installed_data');
      final AppZones usb = makeZones('usb', portable: true);
      createDatabase(usb, usbPassphrase, 'usb_data');

      await backupService.restoreBackup(
        backupPath: await exportStandardBackup(),
        passphrase: backupPassphrase,
        zones: usb,
        keyringStore: hostKeyring,
        databasePassphrase: usbPassphrase,
      );

      final String? hostKeyAfter =
          await hostKeyring.read(KeyringKeys.databaseKey);
      expect(hostKeyAfter, hostDek);
      expect(readMarker(installed, hostKeyAfter), 'installed_data');
    });

    test('HOCH-2 a standard backup restored into a portable install opens with the portable passphrase', () async {
      final AppZones usb = makeZones('usb', portable: true);

      await backupService.restoreBackup(
        backupPath: await exportStandardBackup(),
        passphrase: backupPassphrase,
        zones: usb,
        keyringStore: InMemoryKeyringStore(),
        databasePassphrase: usbPassphrase,
      );

      expect(readMarker(usb, usbPassphrase), 'other_data');
    });

    // Needs the SPEC_V4.md clarification of "alle KeyringStore-Einträge" (Teil 6.2)
    // for portable mode before the fix.
    test('HOCH-2 wiping a portable install keeps the DEK of the installed app', () async {
      final InMemoryKeyringStore hostKeyring = await keyringWith(hostDek);
      final AppZones installed = makeZones('installed');
      createDatabase(installed, hostDek, 'installed_data');
      final AppZones usb = makeZones('usb', portable: true);
      createDatabase(usb, usbPassphrase, 'usb_data');

      await const WipeService().wipeAllAppData(
        zones: usb,
        keyringStore: hostKeyring,
      );

      expect(File(usb.databasePath).existsSync(), isFalse);
      expect(
        readMarker(installed, await hostKeyring.read(KeyringKeys.databaseKey)),
        'installed_data',
      );
    });
  });

  ReviewEvent makeEvent(
    int number, {
    required String deviceId,
    required String phase,
    required String outcome,
    required int ts,
    int? rating,
  }) {
    return ReviewEvent(
      eventId: '018f0000-0000-7000-8000-${number.toString().padLeft(12, '0')}',
      chunkId: 'chk_1',
      deviceId: deviceId,
      phase: phase,
      outcome: outcome,
      fsrsRating: rating,
      paramSetId: FsrsParameterSet.defaultV1.paramSetId,
      rawTimestampUtc: ts,
      timestampUtc: ts,
    );
  }

  group('Replay', () {
    const EventReplayEngine engine = EventReplayEngine();
    final Map<String, FsrsParameterSet> paramSets = <String, FsrsParameterSet>{
      FsrsParameterSet.defaultV1.paramSetId: FsrsParameterSet.defaultV1,
    };
    final List<ReviewEvent> base = <ReviewEvent>[
      makeEvent(
        1,
        deviceId: 'dev_a',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.passed,
        ts: t0,
      ),
      makeEvent(
        2,
        deviceId: 'dev_a',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        ts: t0 + 600,
        rating: FsrsRating.good,
      ),
    ];
    final ReviewEvent lateGood = makeEvent(
      9,
      deviceId: 'dev_a',
      phase: ReviewPhase.srsRecall,
      outcome: ReviewOutcome.passed,
      ts: t0 + 86400 * 10,
      rating: FsrsRating.good,
    );

    test('MITTEL-1 a skipped srs_recall without rating does not block replay of the chunk', () {
      final ReviewEvent skipped = makeEvent(
        5,
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.skipped,
        ts: t0 + 86400 * 2,
      );

      final UserProgressState expected = engine.replayChunk(
        <ReviewEvent>[...base, lateGood],
        paramSets,
        0.90,
      );
      final UserProgressState actual = engine.replayChunk(
        <ReviewEvent>[...base, skipped, lateGood],
        paramSets,
        0.90,
      );

      expect(actual, expected);
    });

    test('MITTEL-2 a late event replayed onto initialState never yields a diverging state', () {
      final ReviewEvent earlyAgain = makeEvent(
        4,
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.failed,
        ts: t0 + 86400 * 4,
        rating: FsrsRating.again,
      );
      final UserProgressState full = engine.replayChunk(
        <ReviewEvent>[...base, earlyAgain, lateGood],
        paramSets,
        0.90,
      );
      final UserProgressState stored = engine.replayChunk(
        <ReviewEvent>[...base, lateGood],
        paramSets,
        0.90,
      );

      final UserProgressState incremental;
      try {
        incremental = engine.replayChunk(
          <ReviewEvent>[earlyAgain],
          paramSets,
          0.90,
          initialState: stored,
        );
      } on ArgumentError {
        return; // Forcing the caller into a full replay is a valid fix.
      } on StateError {
        return;
      }
      expect(incremental, full);
    });
  });

  group('MITTEL-3 chunk status changes', () {
    late AppDatabase db;
    late ContentUpserter upserter;

    MicroChunkRecord chunk(String version, String status) => MicroChunkRecord(
          chunkId: 'chk_1',
          conceptId: 'con_1',
          moduleId: 'mod_1',
          title: 'el pato',
          explanationMd: 'Die Ente',
          contextMd: 'Kontext',
          exampleConnectionsJson: '[]',
          sensoryCuesJson: '[]',
          contentVersion: version,
          contentHash: 'a' * 64,
          status: status,
          updatedAtUtc: t0,
        );

    void sync(List<MicroChunkRecord> chunks) => upserter.syncModuleSnapshot(
          moduleId: 'mod_1',
          incomingChunks: chunks,
          updatedAtUtc: t0 + 1,
        );

    Map<String, Object?> progress() => Map<String, Object?>.from(
          db.select(
            '''
            SELECT lifecycle_state, fsrs_stability, fsrs_difficulty, reps
            FROM user_progress_state WHERE chunk_id = 'chk_1';
            ''',
          ).single,
        );

    Map<String, Object?> expectedProgress(String lifecycleState) =>
        <String, Object?>{
          'lifecycle_state': lifecycleState,
          'fsrs_stability': 14.25,
          'fsrs_difficulty': 4.1,
          'reps': 6,
        };

    setUp(() {
      db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      upserter = ContentUpserter(db);
      db.execute(
        "INSERT INTO domains VALUES ('dom_1', 'Spanisch', 'Text', 'es', '1.0.0', $t0, $t0);",
      );
      db.execute("INSERT INTO modules VALUES ('mod_1', 'dom_1', 'M', 'Text', 0, $t0);");
      db.execute(
        "INSERT INTO concept_nodes VALUES ('con_1', 'mod_1', 'K', 'Text', 0, 'active', $t0);",
      );
      db.execute(
        "INSERT INTO fsrs_parameter_sets VALUES ('fsrs6_default_v1', 'Default', '[]', 1, $t0);",
      );
      sync(<MicroChunkRecord>[chunk('1.0.0', 'active')]);
      db.execute(
        '''
        INSERT INTO user_progress_state (
          chunk_id, param_set_id, lifecycle_state, learning_step_index,
          fsrs_stability, fsrs_difficulty, reps, last_review_utc, next_review_utc,
          updated_at_utc
        ) VALUES ('chk_1', 'fsrs6_default_v1', 'IN_SRS', 1, 14.25, 4.1, 6, $t0, ${t0 + 86400}, $t0);
        ''',
      );
    });
    tearDown(() => db.close());

    test('MITTEL-3 progress is reactivated after archived -> draft -> active', () {
      sync(<MicroChunkRecord>[]);
      expect(progress(), expectedProgress('ARCHIVED'));

      sync(<MicroChunkRecord>[chunk('1.0.1', 'draft')]);
      sync(<MicroChunkRecord>[chunk('1.0.2', 'active')]);
      expect(progress(), expectedProgress('IN_SRS'));
    });

    test('MITTEL-3 progress is archived when a chunk is delivered with status archived', () {
      sync(<MicroChunkRecord>[chunk('1.0.1', 'archived')]);
      expect(progress(), expectedProgress('ARCHIVED'));

      sync(<MicroChunkRecord>[chunk('1.0.2', 'active')]);
      expect(progress(), expectedProgress('IN_SRS'));
    });
  });
}
