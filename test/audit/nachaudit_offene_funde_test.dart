import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/db/content_upserter.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:lernapp/core/sync/event_replay_engine.dart';
import 'package:path/path.dart' as p;

/// Reproductions for the three open findings after the audit of commit e442b98.
///
/// Fund 1: portable backup without database passphrase (SPEC_V4.md Teil 6.2).
/// Fund 3: content updates move `updated_at_utc` backwards (SPEC_V4.md Teil 1.3).
/// Fund 2: full replay loses `ARCHIVED` and `needs_recheck` (SPEC_V4.md Teil 1.3).
void main() {
  const int t0 = 1700000000;
  const int day = 86400;
  const String usbPassphrase = 'usb-passphrase';
  const String srcPassphrase = 'src-passphrase';
  const String backupPassphrase = 'backup-passphrase';

  late Directory root;
  final BackupService backupService = BackupService(
    kdfConfig: Argon2idConfig.fastForTests,
    nowUtcSeconds: () => t0,
  );

  setUp(() => root = Directory.systemTemp.createTempSync('lernapp_offene_funde_'));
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
  String? readMarker(AppZones zones, String key) {
    if (!File(zones.databasePath).existsSync()) return null;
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

  /// Overwrites part of the second database page so SQLCipher's HMAC check fails.
  void corruptSecondPage(String path) {
    final Uint8List bytes = File(path).readAsBytesSync();
    expect(bytes.length, greaterThan(3 * 4096));
    for (int i = 4096 + 100; i < 4096 + 300; i++) {
      bytes[i] = 0xAA;
    }
    File(path).writeAsBytesSync(bytes, flush: true);
  }

  MicroChunkRecord chunk(String version, String status, int updatedAtUtc) =>
      MicroChunkRecord(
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
        updatedAtUtc: updatedAtUtc,
      );

  /// In-memory content database with domain, module, concept and parameter set.
  AppDatabase openContentDb() {
    final AppDatabase db = AppDatabase.open(
      inMemory: true,
      requireEncryption: false,
      factory: const InMemoryDatabaseFactory(),
    );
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
    return db;
  }

  void insertProgress(AppDatabase db, UserProgressState state) {
    final Map<String, Object?> row = state.toMap();
    db.execute(
      'INSERT INTO user_progress_state (${row.keys.join(', ')}) '
      'VALUES (${List<String>.filled(row.length, '?').join(', ')});',
      row.values.toList(),
    );
  }

  UserProgressState readProgress(AppDatabase db) => UserProgressState.fromMap(
        Map<String, Object?>.from(
          db.select("SELECT * FROM user_progress_state WHERE chunk_id = 'chk_1';").single,
        ),
      );

  ReviewEvent makeEvent(
    int number, {
    required String phase,
    required String outcome,
    required int ts,
    int? rating,
    String deviceId = 'dev_a',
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

  const EventReplayEngine engine = EventReplayEngine();
  final Map<String, FsrsParameterSet> paramSets = <String, FsrsParameterSet>{
    FsrsParameterSet.defaultV1.paramSetId: FsrsParameterSet.defaultV1,
  };

  group('SPEC Teil 1.3 Umweg ueber draft', () {
    late AppDatabase db;

    setUp(() => db = openContentDb());
    tearDown(() => db.close());

    test('active -> draft leaves the progress row completely unchanged', () {
      final ContentUpserter upserter = ContentUpserter(db);
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      db.execute(
        '''
        INSERT INTO user_progress_state (
          chunk_id, param_set_id, lifecycle_state, learning_step_index,
          fsrs_stability, fsrs_difficulty, reps, lapses_total, lapses_since_leech,
          last_review_utc, next_review_utc, needs_recheck, last_event_id, updated_at_utc
        ) VALUES ('chk_1', 'fsrs6_default_v1', 'IN_SRS', 1, 14.25, 4.1, 6, 2, 1,
          ${t0 + day}, ${t0 + 15 * day}, 1, 'evt_7', ${t0 + day});
        ''',
      );
      Map<String, Object?> row() => Map<String, Object?>.from(
            db.select("SELECT * FROM user_progress_state WHERE chunk_id = 'chk_1';").single,
          );
      final Map<String, Object?> before = row();

      upserter.syncModuleSnapshot(
        moduleId: 'mod_1',
        incomingChunks: <MicroChunkRecord>[chunk('1.1.0', 'draft', t0 + 30 * day)],
        updatedAtUtc: t0 + 30 * day,
      );

      expect(
        db.select("SELECT status FROM micro_chunks WHERE chunk_id = 'chk_1';").single['status'],
        'draft',
      );
      expect(row(), before);
    });
  });

  group('Fund 1 portable backup requires the database passphrase', () {
    late AppZones usb;
    late Uint8List usbBytesBefore;
    final KeyringStore hostKeyring = _ForbiddenKeyringStore();

    setUp(() {
      usb = makeZones('usb', portable: true);
      createDatabase(usb, usbPassphrase, 'usb_data');
      usbBytesBefore = File(usb.databasePath).readAsBytesSync();
    });

    void expectUsbDatabaseUnchanged() {
      expect(File(usb.databasePath).readAsBytesSync(), usbBytesBefore);
      expect(File('${usb.databasePath}.restore.tmp').existsSync(), isFalse);
      expect(readMarker(usb, usbPassphrase), 'usb_data');
    }

    /// Portable source database exported with its correct passphrase.
    Future<String> exportIntactPortableBackup() async {
      final AppZones src = makeZones('src', portable: true);
      createDatabase(src, srcPassphrase, 'src_data');
      final String path = p.join(root.path, 'src.lernbackup');
      await backupService.exportBackup(
        zones: src,
        keyringStore: hostKeyring,
        passphrase: backupPassphrase,
        outputPath: path,
        databasePassphrase: srcPassphrase,
      );
      return path;
    }

    /// Authentic passphrase-unlock archive whose database is cut to 5000 bytes.
    Future<String> writeTruncatedPortableBackup() async {
      final AppZones src = makeZones('src_truncated', portable: true);
      createDatabase(src, srcPassphrase, 'src_data');
      final Uint8List fullBytes = File(src.databasePath).readAsBytesSync();
      expect(fullBytes.length, greaterThan(5000));
      final String path = p.join(root.path, 'truncated.lernbackup');
      await _writeAuthenticBackupArchive(
        outputPath: path,
        dbBytes: Uint8List.fromList(fullBytes.sublist(0, 5000)),
        databaseKey: null,
        passphrase: backupPassphrase,
        createdAtUtc: t0,
      );
      return path;
    }

    test('Fund 1 portable export of a corrupted database without databasePassphrase is rejected', () async {
      corruptSecondPage(usb.databasePath);
      final String out = p.join(root.path, 'corrupt.lernbackup');

      await expectLater(
        () => backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: out,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(out).existsSync(), isFalse);
      expect(File('$out.tmp').existsSync(), isFalse);
    });

    test('Fund 1 portable export of an intact database without databasePassphrase is rejected', () async {
      final String out = p.join(root.path, 'intact.lernbackup');

      await expectLater(
        () => backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: out,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(out).existsSync(), isFalse);
      expect(File('$out.tmp').existsSync(), isFalse);
    });

    test('Fund 1 portable restore of an intact backup without databasePassphrase keeps the database byte for byte', () async {
      final String backupPath = await exportIntactPortableBackup();

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: backupPassphrase,
          zones: usb,
          keyringStore: hostKeyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectUsbDatabaseUnchanged();
    });

    test('Fund 1 portable restore of a truncated backup without databasePassphrase keeps the database byte for byte', () async {
      final String backupPath = await writeTruncatedPortableBackup();

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: backupPassphrase,
          zones: usb,
          keyringStore: hostKeyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectUsbDatabaseUnchanged();
    });

    // The following cases describe behavior that already holds on e442b98.

    test('Fund 1 empty databasePassphrase is rejected on portable export and restore', () async {
      final String out = p.join(root.path, 'empty.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: out,
          databasePassphrase: '',
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(out).existsSync(), isFalse);

      final String backupPath = await exportIntactPortableBackup();
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: backupPassphrase,
          zones: usb,
          keyringStore: hostKeyring,
          databasePassphrase: '',
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectUsbDatabaseUnchanged();
    });

    test('Fund 1 a passphrase-unlock backup needs databasePassphrase on a standard target too', () async {
      final String backupPath = await exportIntactPortableBackup();
      final AppZones installed = makeZones('installed');
      createDatabase(installed, 'host-dek', 'installed_data');
      final Uint8List installedBefore =
          File(installed.databasePath).readAsBytesSync();
      final InMemoryKeyringStore installedKeyring = InMemoryKeyringStore();
      await installedKeyring.write(KeyringKeys.databaseKey, 'host-dek');

      for (final String? databasePassphrase in <String?>[null, '']) {
        await expectLater(
          () => backupService.restoreBackup(
            backupPath: backupPath,
            passphrase: backupPassphrase,
            zones: installed,
            keyringStore: installedKeyring,
            databasePassphrase: databasePassphrase,
          ),
          throwsA(isA<BackupVerificationException>()),
        );
        expect(File(installed.databasePath).readAsBytesSync(), installedBefore);
        expect(await installedKeyring.read(KeyringKeys.databaseKey), 'host-dek');
      }
    });

    test('Fund 1 portable export and restore work with the right passphrase and reject a wrong one', () async {
      final String wrongOut = p.join(root.path, 'wrong.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: wrongOut,
          databasePassphrase: 'wrong-passphrase',
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(wrongOut).existsSync(), isFalse);

      final String backupPath = await exportIntactPortableBackup();

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: backupPassphrase,
          zones: usb,
          keyringStore: hostKeyring,
          databasePassphrase: 'wrong-passphrase',
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectUsbDatabaseUnchanged();

      await backupService.restoreBackup(
        backupPath: backupPath,
        passphrase: backupPassphrase,
        zones: usb,
        keyringStore: hostKeyring,
        databasePassphrase: srcPassphrase,
      );
      expect(readMarker(usb, srcPassphrase), 'src_data');
    });

    test('Fund 1 portable restore of a truncated backup is rejected even with the right passphrase', () async {
      final String backupPath = await writeTruncatedPortableBackup();

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: backupPassphrase,
          zones: usb,
          keyringStore: hostKeyring,
          databasePassphrase: srcPassphrase,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectUsbDatabaseUnchanged();
    });

    test('Fund 1 portable export of a corrupted database is rejected even with the right passphrase', () async {
      corruptSecondPage(usb.databasePath);
      final String out = p.join(root.path, 'corrupt_with_pass.lernbackup');

      await expectLater(
        () => backupService.exportBackup(
          zones: usb,
          keyringStore: hostKeyring,
          passphrase: backupPassphrase,
          outputPath: out,
          databasePassphrase: usbPassphrase,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(out).existsSync(), isFalse);
    });
  });

  group('Fund 3 content updates never move updated_at_utc backwards', () {
    late AppDatabase db;
    late ContentUpserter upserter;
    const int storedUpdatedAt = t0 + 10 * day;
    const int olderContentTs = t0 + 5 * day;

    UserProgressState storedProgress(String lifecycleState) => UserProgressState(
          chunkId: 'chk_1',
          paramSetId: FsrsParameterSet.defaultV1.paramSetId,
          lifecycleState: lifecycleState,
          learningStepIndex: 1,
          fsrsStability: 14.25,
          fsrsDifficulty: 4.1,
          reps: 6,
          lapsesTotal: 1,
          lapsesSinceLeech: 0,
          lastReviewUtc: storedUpdatedAt,
          nextReviewUtc: storedUpdatedAt + 14 * day,
          needsRecheck: false,
          lastEventId: 'evt_9',
          updatedAtUtc: storedUpdatedAt,
        );

    setUp(() {
      db = openContentDb();
      upserter = ContentUpserter(db);
    });
    tearDown(() => db.close());

    test('Fund 3 MAJOR update with an older timestamp keeps updated_at_utc', () {
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, storedProgress(LifecycleState.inSrs));

      expect(
        upserter.upsertChunk(chunk('2.0.0', 'active', olderContentTs)),
        ContentUpsertOutcome.updatedMajorRecheck,
      );

      final UserProgressState after = readProgress(db);
      expect(after.needsRecheck, isTrue);
      expect(after.updatedAtUtc, storedUpdatedAt);
    });

    test('Fund 3 direct archived delivery with an older timestamp keeps updated_at_utc', () {
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, storedProgress(LifecycleState.inSrs));

      upserter.upsertChunk(chunk('1.0.1', 'archived', olderContentTs));

      final UserProgressState after = readProgress(db);
      expect(after.lifecycleState, LifecycleState.archived);
      expect(after.updatedAtUtc, storedUpdatedAt);
    });

    test('Fund 3 reactivation with an older timestamp keeps updated_at_utc', () {
      upserter.upsertChunk(chunk('1.0.0', 'archived', t0));
      insertProgress(db, storedProgress(LifecycleState.archived));

      upserter.upsertChunk(chunk('1.0.1', 'active', olderContentTs));

      final UserProgressState after = readProgress(db);
      expect(after.lifecycleState, LifecycleState.inSrs);
      expect(after.updatedAtUtc, storedUpdatedAt);
    });

    test('Fund 3 chunk missing from the snapshot with an older timestamp keeps updated_at_utc', () {
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, storedProgress(LifecycleState.inSrs));

      final ContentUpsertReport report = upserter.syncModuleSnapshot(
        moduleId: 'mod_1',
        incomingChunks: const <MicroChunkRecord>[],
        updatedAtUtc: olderContentTs,
      );

      expect(report.archivedChunkIds, <String>['chk_1']);
      final UserProgressState after = readProgress(db);
      expect(after.lifecycleState, LifecycleState.archived);
      expect(after.updatedAtUtc, storedUpdatedAt);
    });

    // Counter-check, already true on e442b98: a newer content timestamp still wins.
    test('Fund 3 MAJOR update with a newer timestamp advances updated_at_utc', () {
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, storedProgress(LifecycleState.inSrs));

      upserter.upsertChunk(chunk('2.0.0', 'active', storedUpdatedAt + day));

      expect(readProgress(db).updatedAtUtc, storedUpdatedAt + day);
    });

    test('Fund 3 a late leech_rehab after a MAJOR update is refused by incremental replay', () {
      final List<ReviewEvent> events = <ReviewEvent>[
        makeEvent(1, phase: ReviewPhase.comprehension, outcome: ReviewOutcome.passed, ts: t0),
        makeEvent(
          2,
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          ts: t0 + 600,
          rating: FsrsRating.good,
        ),
        for (int k = 1; k <= 4; k++)
          makeEvent(
            2 + k,
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.failed,
            ts: t0 + k * day,
            rating: FsrsRating.again,
          ),
        makeEvent(
          7,
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          ts: t0 + 10 * day,
          rating: FsrsRating.good,
        ),
      ];
      final ReviewEvent lateRehab = makeEvent(
        8,
        phase: ReviewPhase.leechRehab,
        outcome: ReviewOutcome.passed,
        ts: t0 + 7 * day,
      );

      final UserProgressState replayed =
          engine.replayChunk(events, paramSets, 0.90);
      expect(replayed.lifecycleState, LifecycleState.leechPaused);
      expect(replayed.updatedAtUtc, t0 + 10 * day);

      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, replayed);
      upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day));
      final UserProgressState stored = readProgress(db);

      final UserProgressState full = engine.replayChunk(
        <ReviewEvent>[...events, lateRehab],
        paramSets,
        0.90,
      );
      expect(full.learningStepIndex, 1);
      expect(full.reps, 2);

      expect(
        () => engine.replayChunk(
          <ReviewEvent>[lateRehab],
          paramSets,
          0.90,
          initialState: stored,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Fund 2 full replay keeps ARCHIVED and needs_recheck from content', () {
    late AppDatabase db;
    late ContentUpserter upserter;

    // Card in the regular SRS phase (learningStepIndex 1, reps 2).
    final List<ReviewEvent> base = <ReviewEvent>[
      makeEvent(1, phase: ReviewPhase.comprehension, outcome: ReviewOutcome.passed, ts: t0),
      makeEvent(
        2,
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        ts: t0 + 600,
        rating: FsrsRating.good,
      ),
      makeEvent(
        3,
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        ts: t0 + 3 * day,
        rating: FsrsRating.good,
      ),
    ];
    late UserProgressState eventState;

    ReviewEvent good(int number, int ts, {String deviceId = 'dev_a'}) => makeEvent(
          number,
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          ts: ts,
          rating: FsrsRating.good,
          deviceId: deviceId,
        );

    ReviewEvent skipped(int number, int ts, {String deviceId = 'dev_a'}) => makeEvent(
          number,
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.skipped,
          ts: ts,
          deviceId: deviceId,
        );

    UserProgressState full(
      List<ReviewEvent> events,
      String chunkStatus,
      UserProgressState? storedState,
    ) =>
        engine.replayFullChunk(
          events: events,
          paramSetMap: paramSets,
          targetRetention: 0.90,
          chunkStatus: chunkStatus,
          storedState: storedState,
        );

    /// Stores the event-only state of [events] and applies [contentUpdates].
    UserProgressState storeThen(
      List<ReviewEvent> events,
      void Function() contentUpdates,
    ) {
      upserter.upsertChunk(chunk('1.0.0', 'active', t0));
      insertProgress(db, engine.replayChunk(events, paramSets, 0.90));
      contentUpdates();
      return readProgress(db);
    }

    void archiveBySnapshot(int ts) => upserter.syncModuleSnapshot(
          moduleId: 'mod_1',
          incomingChunks: const <MicroChunkRecord>[],
          updatedAtUtc: ts,
        );

    setUp(() {
      db = openContentDb();
      upserter = ContentUpserter(db);
      eventState = engine.replayChunk(base, paramSets, 0.90);
      expect(eventState.lifecycleState, LifecycleState.inSrs);
      expect(eventState.learningStepIndex, 1);
      expect(eventState.reps, 2);
    });
    tearDown(() => db.close());

    test('Fund 2 a chunk archived after storing replays as ARCHIVED with unchanged FSRS values', () {
      final UserProgressState stored =
          storeThen(base, () => archiveBySnapshot(t0 + 5 * day));
      expect(stored.lifecycleState, LifecycleState.archived);

      final UserProgressState result = full(base, 'archived', stored);

      expect(result.lifecycleState, LifecycleState.archived);
      expect(result.fsrsStability, eventState.fsrsStability);
      expect(result.fsrsDifficulty, eventState.fsrsDifficulty);
      expect(result.reps, eventState.reps);
      expect(result.nextReviewUtc, eventState.nextReviewUtc);
      expect(result, stored);
    });

    test('Fund 2 archived -> draft keeps ARCHIVED in a full replay', () {
      final UserProgressState stored = storeThen(base, () {
        archiveBySnapshot(t0 + 5 * day);
        upserter.upsertChunk(chunk('1.0.1', 'draft', t0 + 6 * day));
      });
      expect(stored.lifecycleState, LifecycleState.archived);

      final UserProgressState result = full(base, 'draft', stored);

      expect(result.lifecycleState, LifecycleState.archived);
      expect(result, stored);
    });

    test('Fund 2 active -> draft yields the state from the events', () {
      final UserProgressState stored = storeThen(
        base,
        () => upserter.upsertChunk(chunk('1.0.1', 'draft', t0 + 6 * day)),
      );

      expect(full(base, 'draft', stored), eventState);
    });

    test('Fund 2 status active yields the state from the events even for a stored ARCHIVED', () {
      final UserProgressState stored =
          eventState.copyWith(lifecycleState: LifecycleState.archived);

      expect(full(base, 'active', stored), eventState);
    });

    test('Fund 2 needs_recheck survives a full replay after a MAJOR update and the replay is idempotent', () {
      for (final int majorTs in <int>[t0 + 2 * day, t0 + 5 * day]) {
        db.execute('DELETE FROM user_progress_state;');
        db.execute('DELETE FROM micro_chunks;');
        final UserProgressState stored = storeThen(
          base,
          () => upserter.upsertChunk(chunk('2.0.0', 'active', majorTs)),
        );
        expect(stored.needsRecheck, isTrue);

        final UserProgressState first = full(base, 'active', stored);
        expect(first.needsRecheck, isTrue);
        expect(first, stored);

        expect(full(base, 'active', first), first);
      }
    });

    test('Fund 2 needs_recheck survives a newer skipped event', () {
      final UserProgressState stored = storeThen(
        base,
        () => upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day)),
      );
      final List<ReviewEvent> events = <ReviewEvent>[...base, skipped(10, t0 + 6 * day)];

      final UserProgressState result = full(events, 'active', stored);

      expect(result.needsRecheck, isTrue);
      expect(
        result,
        engine.replayChunk(events, paramSets, 0.90).copyWith(needsRecheck: true),
      );
    });

    test('Fund 2 needs_recheck survives a late rating older than or equal to updated_at_utc', () {
      final UserProgressState stored = storeThen(
        base,
        () => upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day)),
      );
      expect(stored.updatedAtUtc, t0 + 5 * day);

      for (final int lateTs in <int>[t0 + 4 * day, t0 + 5 * day]) {
        final List<ReviewEvent> events = <ReviewEvent>[...base, good(10, lateTs)];

        final UserProgressState result = full(events, 'active', stored);

        expect(result.needsRecheck, isTrue, reason: 'late rating at $lateTs');
        expect(
          result,
          engine
              .replayChunk(events, paramSets, 0.90)
              .copyWith(needsRecheck: true, updatedAtUtc: t0 + 5 * day),
        );
      }
    });

    test('Fund 2 needs_recheck survives a newer rating without effect on a LEECH_PAUSED card', () {
      final List<ReviewEvent> leechEvents = <ReviewEvent>[
        ...base.take(2),
        for (int k = 1; k <= 4; k++)
          makeEvent(
            3 + k,
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.failed,
            ts: t0 + k * day,
            rating: FsrsRating.again,
          ),
      ];
      final UserProgressState stored = storeThen(
        leechEvents,
        () => upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day)),
      );
      expect(stored.lifecycleState, LifecycleState.leechPaused);
      final List<ReviewEvent> events = <ReviewEvent>[...leechEvents, good(10, t0 + 10 * day)];

      final UserProgressState result = full(events, 'active', stored);

      expect(result.lifecycleState, LifecycleState.leechPaused);
      expect(result.needsRecheck, isTrue);
    });

    test('Fund 2 a newer effective rating clears needs_recheck', () {
      final UserProgressState stored = storeThen(
        base,
        () => upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day)),
      );
      expect(stored.needsRecheck, isTrue);
      expect(stored.learningStepIndex, greaterThanOrEqualTo(1));
      final List<ReviewEvent> events = <ReviewEvent>[...base, good(10, t0 + 6 * day)];

      final UserProgressState result = full(events, 'active', stored);

      expect(result.needsRecheck, isFalse);
      expect(result, engine.replayChunk(events, paramSets, 0.90));
    });

    test('Fund 2 the order of the passed events does not change the result', () {
      final UserProgressState stored = storeThen(
        base,
        () => upserter.upsertChunk(chunk('2.0.0', 'active', t0 + 5 * day)),
      );
      final List<ReviewEvent> events = <ReviewEvent>[
        ...base,
        good(10, t0 + 4 * day, deviceId: 'dev_b'),
        skipped(11, t0 + 5 * day, deviceId: 'dev_b'),
        skipped(12, t0 + 6 * day, deviceId: 'dev_b'),
        good(13, t0 + 6 * day, deviceId: 'dev_c'),
        base[1],
      ];
      final UserProgressState expected = full(events, 'draft', stored);

      final math.Random random = math.Random(42);
      for (int i = 0; i < 20; i++) {
        final List<ReviewEvent> shuffled = List<ReviewEvent>.of(events)..shuffle(random);
        expect(full(shuffled, 'draft', stored), expected);
      }
      expect(full(events.reversed.toList(), 'draft', stored), expected);
    });

    test('Fund 2 without a stored state needs_recheck is false and archived still yields ARCHIVED', () {
      expect(full(base, 'active', null), eventState);
      expect(full(base, 'draft', null), eventState);
      expect(
        full(base, 'archived', null),
        eventState.copyWith(lifecycleState: LifecycleState.archived),
      );
    });

    test('Fund 2 unknown chunkStatus, foreign storedState and empty events throw ArgumentError', () {
      expect(() => full(base, 'deleted', null), throwsArgumentError);
      expect(
        () => full(base, 'active', eventState.copyWith(chunkId: 'chk_other')),
        throwsArgumentError,
      );
      expect(() => full(const <ReviewEvent>[], 'active', null), throwsArgumentError);
      expect(() => full(const <ReviewEvent>[], 'active', eventState), throwsArgumentError);
    });
  });
}

/// Builds a cryptographically valid `.lernbackup` around arbitrary [dbBytes].
///
/// Copy of the helper in `test/core/security/backup_wipe_roundtrip_test.dart`.
Future<void> _writeAuthenticBackupArchive({
  required String outputPath,
  required Uint8List dbBytes,
  required String? databaseKey,
  required String passphrase,
  required int createdAtUtc,
}) async {
  final bool requiresPassphraseUnlock = databaseKey == null;
  final List<int> salt = List<int>.generate(16, (int i) => i + 1);
  final List<int> nonce = List<int>.generate(12, (int i) => i + 1);

  List<int> canonicalJson(Map<String, Object?> map) {
    final List<String> keys = map.keys.toList()..sort();
    return utf8.encode(
      jsonEncode(<String, Object?>{for (final String k in keys) k: map[k]}),
    );
  }

  Future<String> sha256Hex(List<int> bytes) async {
    final Hash hash = await Sha256().hash(bytes);
    return hash.bytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  final Map<String, Object?> aad = <String, Object?>{
    'format_version': 1,
    'created_at_utc': createdAtUtc,
    'kdf': 'argon2id',
    'kdf_memory_kib': Argon2idConfig.fastForTests.memoryKiB,
    'kdf_iterations': Argon2idConfig.fastForTests.iterations,
    'kdf_parallelism': Argon2idConfig.fastForTests.parallelism,
    'cipher': 'aes-256-gcm',
    'requires_passphrase_unlock': requiresPassphraseUnlock,
    'salt_b64': base64Encode(salt),
    'nonce_b64': base64Encode(nonce),
  };
  final SecretKey derivedKey = await Argon2id(
    memory: Argon2idConfig.fastForTests.memoryKiB,
    iterations: Argon2idConfig.fastForTests.iterations,
    parallelism: Argon2idConfig.fastForTests.parallelism,
    hashLength: Argon2idConfig.fastForTests.hashLength,
  ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  final SecretBox box = await AesGcm.with256bits().encrypt(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'db_bytes_b64': base64Encode(dbBytes),
        'database_key': databaseKey,
        'requires_passphrase_unlock': requiresPassphraseUnlock,
      }),
    ),
    secretKey: derivedKey,
    nonce: nonce,
    aad: canonicalJson(aad),
  );
  final Map<String, Object?> manifest = <String, Object?>{
    ...aad,
    'mac_b64': base64Encode(box.mac.bytes),
    'payload_sha256': await sha256Hex(box.cipherText),
  };
  manifest['manifest_sha256'] = await sha256Hex(canonicalJson(manifest));
  File(outputPath).writeAsStringSync(
    jsonEncode(<String, Object?>{
      'manifest': manifest,
      'ciphertext_b64': base64Encode(box.cipherText),
    }),
  );
}

/// Host keyring that must never be touched in portable mode.
class _ForbiddenKeyringStore implements KeyringStore {
  @override
  Future<String?> read(String key) async =>
      throw StateError('Portable mode must never read the host keyring.');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('Portable mode must never write the host keyring.');

  @override
  Future<void> delete(String key) async =>
      throw StateError('Portable mode must never delete from the host keyring.');

  @override
  Future<void> deleteAll() async =>
      throw StateError('Portable mode must never clear the host keyring.');
}
