import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/db/content_upserter.dart';
import 'package:lernapp/core/db/schema_v1.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  const int baseUtc = 1700000000;

  void seedBaseGraph(AppDatabase db) {
    db.execute(
      '''
      INSERT INTO domains (domain_id, title, description, language_code, version, created_at_utc, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['dom_es', 'Spanisch', 'Alltag & Beruf', 'es', '1.0.0', baseUtc, baseUtc],
    );
    db.execute(
      '''
      INSERT INTO modules (module_id, domain_id, title, description, sort_order, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['mod_a1', 'dom_es', 'Modul A1', 'Basis', 1, baseUtc],
    );
    db.execute(
      '''
      INSERT INTO concept_nodes (concept_id, module_id, title, summary_md, sort_order, status, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['con_1', 'mod_a1', 'Konzept 1', 'Kurzfassung', 1, 'active', baseUtc],
    );
    db.execute(
      '''
      INSERT INTO fsrs_parameter_sets (param_set_id, name, weights_json, is_default, created_at_utc)
      VALUES (?, ?, ?, ?, ?);
      ''',
      <Object?>['fsrs6_default_v1', 'Default', '[]', 1, baseUtc],
    );
  }

  MicroChunkRecord makeChunk({
    String chunkId = 'chunk_1',
    String version = '1.0.0',
    String title = 'el pato',
    String explanationMd = 'Die Ente',
    String hash = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    String status = 'active',
    int updatedAtUtc = baseUtc,
  }) {
    return MicroChunkRecord(
      chunkId: chunkId,
      conceptId: 'con_1',
      moduleId: 'mod_a1',
      title: title,
      explanationMd: explanationMd,
      contextMd: 'Kontext im Restaurant.',
      exampleConnectionsJson: '[]',
      sensoryCuesJson: '[]',
      strictMinimalPairsJson: '[]',
      memoryPairsJson: '[]',
      mediaAssetsJson: '[]',
      contentVersion: version,
      contentHash: hash,
      status: status,
      sourcePath: 'assets/content/es_pro_a1_b1/$chunkId.md',
      updatedAtUtc: updatedAtUtc,
    );
  }

  void seedUserData(AppDatabase db, {String chunkId = 'chunk_1'}) {
    db.execute(
      '''
      INSERT INTO user_progress_state (
        chunk_id, param_set_id, lifecycle_state, learning_step_index,
        fsrs_stability, fsrs_difficulty, reps, lapses_total, lapses_since_leech,
        last_review_utc, next_review_utc, needs_recheck, last_event_id, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        chunkId,
        'fsrs6_default_v1',
        'IN_SRS',
        1,
        12.5,
        4.2,
        5,
        1,
        1,
        baseUtc,
        baseUtc + 86400 * 12,
        0,
        'evt_1',
        baseUtc,
      ],
    );
    db.execute(
      '''
      INSERT INTO mnemonic_card_state (
        chunk_id, selected_connection_word, custom_connection_md,
        elaborated_story_md, sensory_tags_json, device_id, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        chunkId,
        'Patenschaft',
        'Eigene Brücke',
        'Geschichte',
        '["visual","sound"]',
        'dev_a',
        baseUtc,
      ],
    );
    db.execute(
      '''
      INSERT INTO mnemonic_card_history (
        history_id, chunk_id, selected_connection_word, custom_connection_md,
        elaborated_story_md, sensory_tags_json, device_id, updated_at_utc,
        archived_at_utc, archive_reason
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'hist_1',
        chunkId,
        'Altes Wort',
        'Alte Brücke',
        '',
        '["visual"]',
        'dev_b',
        baseUtc - 10,
        baseUtc,
        'lww_conflict',
      ],
    );
    db.execute(
      '''
      INSERT INTO review_events (
        event_id, chunk_id, task_id, session_group_id, device_id, phase,
        outcome, fsrs_rating, confidence_level, elaboration_time_ms,
        param_set_id, raw_timestamp_utc, timestamp_utc, metadata_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'evt_1',
        chunkId,
        'task_1',
        null,
        'dev_a',
        'srs_recall',
        'passed',
        3,
        3,
        4200,
        'fsrs6_default_v1',
        baseUtc,
        baseUtc,
        '{}',
      ],
    );
  }

  group('IT-01 Schema v1, No-Cascade & ContentUpserter', () {
    test('creates all 13 tables, 3 indexes, foreign_keys=ON and RESTRICT only', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);

      final fkEnabled = db.select('PRAGMA foreign_keys;');
      expect(fkEnabled.single.values.single, 1);

      final tables = db
          .select("SELECT name FROM sqlite_master WHERE type = 'table';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(tables.containsAll(SchemaV1.allTableNames), isTrue);
      expect(SchemaV1.allTableNames.length, 13);

      final indexes = db
          .select("SELECT name FROM sqlite_master WHERE type = 'index';")
          .map((r) => r['name'] as String)
          .toSet();
      expect(indexes.containsAll(SchemaV1.allIndexNames), isTrue);
      expect(SchemaV1.allIndexNames.length, 3);

      for (final ddl in <String>[
        ...SchemaV1.tableStatements,
        ...SchemaV1.indexStatements,
      ]) {
        expect(ddl.toUpperCase().contains('CASCADE'), isFalse,
            reason: 'DDL must never use CASCADE: $ddl');
      }

      const userTables = <String>[
        'user_progress_state',
        'mnemonic_card_state',
        'mnemonic_card_history',
        'review_events',
      ];
      for (final table in userTables) {
        final fks = db.select('PRAGMA foreign_key_list($table);');
        final chunkFks = fks.where((r) => r['table'] == 'micro_chunks').toList();
        expect(chunkFks, isNotEmpty, reason: '$table must reference micro_chunks');
        for (final fk in chunkFks) {
          expect(fk['on_delete'], 'RESTRICT',
              reason: '$table FK to micro_chunks must be ON DELETE RESTRICT');
        }
      }
    });

    test('blocks deleting referenced micro_chunks via ON DELETE RESTRICT', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      final upserter = ContentUpserter(db);
      upserter.upsertChunk(makeChunk());
      seedUserData(db);

      expect(
        () => db.execute('DELETE FROM micro_chunks WHERE chunk_id = ?;', <Object?>['chunk_1']),
        throwsA(isA<SqliteException>()),
      );

      expect(
        db.select('SELECT count(*) AS c FROM user_progress_state;').single['c'],
        1,
      );
      expect(
        db.select('SELECT count(*) AS c FROM mnemonic_card_state;').single['c'],
        1,
      );
      expect(
        db.select('SELECT count(*) AS c FROM mnemonic_card_history;').single['c'],
        1,
      );
      expect(
        db.select('SELECT count(*) AS c FROM review_events;').single['c'],
        1,
      );
    });

    test('PATCH and MINOR updates preserve user progress without INSERT OR REPLACE', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      final upserter = ContentUpserter(db);
      upserter.upsertChunk(makeChunk(version: '1.0.0'));
      seedUserData(db);

      final patchResult = upserter.upsertChunk(
        makeChunk(
          version: '1.0.1',
          title: 'el pato (korrigiert)',
          hash: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          updatedAtUtc: baseUtc + 100,
        ),
      );
      expect(patchResult, ContentUpsertOutcome.updatedMinorOrPatch);

      final minorResult = upserter.upsertChunk(
        makeChunk(
          version: '1.1.0',
          title: 'el pato (korrigiert)',
          explanationMd: 'Die Ente (ergänzt)',
          hash: 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
          updatedAtUtc: baseUtc + 200,
        ),
      );
      expect(minorResult, ContentUpsertOutcome.updatedMinorOrPatch);

      final chunkRow = db.select(
        'SELECT title, explanation_md, content_version, content_hash FROM micro_chunks WHERE chunk_id = ?;',
        <Object?>['chunk_1'],
      ).single;
      expect(chunkRow['title'], 'el pato (korrigiert)');
      expect(chunkRow['explanation_md'], 'Die Ente (ergänzt)');
      expect(chunkRow['content_version'], '1.1.0');
      expect(
        chunkRow['content_hash'],
        'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
      );

      final progress = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['chunk_1'],
      ).single;
      expect(progress['fsrs_stability'], 12.5);
      expect(progress['fsrs_difficulty'], 4.2);
      expect(progress['reps'], 5);
      expect(progress['lapses_total'], 1);
      expect(progress['next_review_utc'], baseUtc + 86400 * 12);
      expect(progress['needs_recheck'], 0);
      expect(
        db.select('SELECT count(*) AS c FROM review_events;').single['c'],
        1,
      );
      expect(
        db.select('SELECT count(*) AS c FROM mnemonic_card_state;').single['c'],
        1,
      );
      expect(
        db.select('SELECT count(*) AS c FROM mnemonic_card_history;').single['c'],
        1,
      );
    });

    test('MAJOR update sets needs_recheck=1 without resetting FSRS state', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      final upserter = ContentUpserter(db);
      upserter.upsertChunk(makeChunk(version: '1.1.0'));
      seedUserData(db);

      final majorResult = upserter.upsertChunk(
        makeChunk(
          version: '2.0.0',
          explanationMd: 'Grundlegend überarbeitete Erklärung.',
          hash: 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
          updatedAtUtc: baseUtc + 300,
        ),
      );
      expect(majorResult, ContentUpsertOutcome.updatedMajorRecheck);

      final progress = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['chunk_1'],
      ).single;
      expect(progress['needs_recheck'], 1);
      expect(progress['fsrs_stability'], 12.5);
      expect(progress['fsrs_difficulty'], 4.2);
      expect(progress['reps'], 5);
      expect(progress['lapses_total'], 1);
      expect(progress['next_review_utc'], baseUtc + 86400 * 12);
    });

    test('rejects version downgrades', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      final upserter = ContentUpserter(db);
      upserter.upsertChunk(makeChunk(version: '2.0.0'));

      expect(
        () => upserter.upsertChunk(makeChunk(version: '1.9.9')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('syncModuleSnapshot archives removed chunks without deleting user data', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      final upserter = ContentUpserter(db);
      upserter.upsertChunk(makeChunk(chunkId: 'chunk_1', version: '1.0.0'));
      upserter.upsertChunk(makeChunk(chunkId: 'chunk_2', version: '1.0.0'));
      seedUserData(db, chunkId: 'chunk_1');

      final report = upserter.syncModuleSnapshot(
        moduleId: 'mod_a1',
        incomingChunks: <MicroChunkRecord>[
          makeChunk(chunkId: 'chunk_2', version: '1.0.1'),
          makeChunk(chunkId: 'chunk_3', version: '1.0.0'),
        ],
        updatedAtUtc: baseUtc + 500,
      );

      expect(report.insertedCount, 1);
      expect(report.updatedMinorOrPatchCount, 1);
      expect(report.updatedMajorRecheckCount, 0);
      expect(report.archivedCount, 1);
      expect(report.archivedChunkIds, <String>['chunk_1']);

      final archivedChunk = db.select(
        'SELECT status FROM micro_chunks WHERE chunk_id = ?;',
        <Object?>['chunk_1'],
      ).single;
      expect(archivedChunk['status'], 'archived');

      final archivedProgress = db.select(
        'SELECT lifecycle_state, fsrs_stability FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['chunk_1'],
      ).single;
      expect(archivedProgress['lifecycle_state'], 'ARCHIVED');
      expect(archivedProgress['fsrs_stability'], 12.5);
      expect(
        db.select('SELECT count(*) AS c FROM review_events;').single['c'],
        1,
      );
    });

    test('reactivates ARCHIVED progress when an archived chunk returns as active while preserving FSRS values and MAJOR recheck', () {
      final db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      seedBaseGraph(db);

      void insertProgress({
        required String chunkId,
        required double stability,
        required double difficulty,
        required int reps,
        required int lapsesTotal,
        required int lapsesSinceLeech,
        required int? lastReviewUtc,
      }) {
        db.execute(
          '''
          INSERT INTO user_progress_state (
            chunk_id, param_set_id, lifecycle_state, learning_step_index,
            fsrs_stability, fsrs_difficulty, reps, lapses_total, lapses_since_leech,
            last_review_utc, next_review_utc, needs_recheck, last_event_id, updated_at_utc
          ) VALUES (?, ?, 'IN_SRS', 1, ?, ?, ?, ?, ?, ?, ?, 0, 'evt_x', ?);
          ''',
          <Object?>[
            chunkId,
            'fsrs6_default_v1',
            stability,
            difficulty,
            reps,
            lapsesTotal,
            lapsesSinceLeech,
            lastReviewUtc,
            lastReviewUtc == null ? null : lastReviewUtc + 86400 * 5,
            baseUtc,
          ],
        );
      }

      final upserter = ContentUpserter(db);
      for (final String id in <String>[
        'c_leech',
        'c_locked',
        'c_srs',
        'c_major',
        'c_draft',
      ]) {
        upserter.upsertChunk(makeChunk(chunkId: id, version: '1.0.0'));
      }
      insertProgress(
        chunkId: 'c_leech',
        stability: 3.2,
        difficulty: 6.1,
        reps: 4,
        lapsesTotal: 5,
        lapsesSinceLeech: 4,
        lastReviewUtc: baseUtc,
      );
      insertProgress(
        chunkId: 'c_locked',
        stability: 0.0,
        difficulty: 5.0,
        reps: 0,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: null,
      );
      insertProgress(
        chunkId: 'c_srs',
        stability: 12.5,
        difficulty: 4.2,
        reps: 5,
        lapsesTotal: 2,
        lapsesSinceLeech: 2,
        lastReviewUtc: baseUtc,
      );
      insertProgress(
        chunkId: 'c_major',
        stability: 9.0,
        difficulty: 4.8,
        reps: 3,
        lapsesTotal: 1,
        lapsesSinceLeech: 1,
        lastReviewUtc: baseUtc,
      );
      insertProgress(
        chunkId: 'c_draft',
        stability: 7.0,
        difficulty: 5.0,
        reps: 2,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: baseUtc,
      );

      // Archive all 5 chunks via empty module snapshot.
      upserter.syncModuleSnapshot(
        moduleId: 'mod_a1',
        incomingChunks: const <MicroChunkRecord>[],
        updatedAtUtc: baseUtc + 100,
      );
      for (final String id in <String>[
        'c_leech',
        'c_locked',
        'c_srs',
        'c_major',
        'c_draft',
      ]) {
        expect(
          db.select(
            'SELECT lifecycle_state FROM user_progress_state WHERE chunk_id = ?;',
            <Object?>[id],
          ).single['lifecycle_state'],
          'ARCHIVED',
        );
      }

      // Return c_leech, c_locked, c_srs, c_major as active, and c_draft as draft.
      upserter.syncModuleSnapshot(
        moduleId: 'mod_a1',
        incomingChunks: <MicroChunkRecord>[
          makeChunk(chunkId: 'c_leech', version: '1.0.1', status: 'active', updatedAtUtc: baseUtc + 200),
          makeChunk(chunkId: 'c_locked', version: '1.1.0', status: 'active', updatedAtUtc: baseUtc + 200),
          makeChunk(chunkId: 'c_srs', version: '1.1.0', status: 'active', updatedAtUtc: baseUtc + 200),
          makeChunk(chunkId: 'c_major', version: '2.0.0', status: 'active', updatedAtUtc: baseUtc + 200),
          makeChunk(chunkId: 'c_draft', version: '1.0.1', status: 'draft', updatedAtUtc: baseUtc + 200),
        ],
        updatedAtUtc: baseUtc + 200,
      );

      final leechRow = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['c_leech'],
      ).single;
      expect(leechRow['lifecycle_state'], 'LEECH_PAUSED');
      expect(leechRow['fsrs_stability'], 3.2);
      expect(leechRow['reps'], 4);
      expect(leechRow['lapses_total'], 5);
      expect(leechRow['lapses_since_leech'], 4);
      expect(leechRow['needs_recheck'], 0);

      final lockedRow = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['c_locked'],
      ).single;
      expect(lockedRow['lifecycle_state'], 'LOCKED');
      expect(lockedRow['fsrs_stability'], 0.0);
      expect(lockedRow['reps'], 0);
      expect(lockedRow['needs_recheck'], 0);

      final srsRow = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['c_srs'],
      ).single;
      expect(srsRow['lifecycle_state'], 'IN_SRS');
      expect(srsRow['fsrs_stability'], 12.5);
      expect(srsRow['fsrs_difficulty'], 4.2);
      expect(srsRow['reps'], 5);
      expect(srsRow['lapses_total'], 2);
      expect(srsRow['lapses_since_leech'], 2);
      expect(srsRow['needs_recheck'], 0);

      final majorRow = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['c_major'],
      ).single;
      expect(majorRow['lifecycle_state'], 'IN_SRS');
      expect(majorRow['needs_recheck'], 1);
      expect(majorRow['fsrs_stability'], 9.0);
      expect(majorRow['reps'], 3);
      expect(majorRow['lapses_total'], 1);
      expect(majorRow['lapses_since_leech'], 1);

      final draftRow = db.select(
        'SELECT * FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['c_draft'],
      ).single;
      expect(draftRow['lifecycle_state'], 'ARCHIVED');
    });

    test('throws DatabaseSecurityException when encryption key is missing or SQLCipher is absent', () {
      expect(
        () => AppDatabase.open(
          inMemory: true,
          requireEncryption: true,
          encryptionKey: '',
          factory: const InMemoryDatabaseFactory(),
        ),
        throwsA(isA<DatabaseSecurityException>()),
      );

      expect(
        () => AppDatabase.open(
          inMemory: true,
          requireEncryption: true,
          encryptionKey: null,
          factory: const InMemoryDatabaseFactory(),
        ),
        throwsA(isA<DatabaseSecurityException>()),
      );

      final fakeFactory = _NoCipherDatabaseFactory();
      expect(
        () => AppDatabase.open(
          inMemory: true,
          requireEncryption: true,
          encryptionKey: 'top-secret-key',
          factory: fakeFactory,
        ),
        throwsA(isA<DatabaseSecurityException>()),
      );
      expect(fakeFactory.lastDbClosed, isTrue);
    });

    test('real file SQLCipher database encrypts bytes and rejects wrong key', () {
      final tempDir = Directory.systemTemp.createTempSync('lernapp_it01_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final dbPath = p.join(tempDir.path, 'encrypted_it01.db');
      const secretKey = 'it01-strong-secret-key';
      const marker = 'SECRET_PLAINTEXT_MARKER';

      final db = AppDatabase.open(
        path: dbPath,
        encryptionKey: secretKey,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      expect(db.cipherVersion.trim(), isNotEmpty);
      final pragmaRows = db.select('PRAGMA cipher_version;');
      expect(pragmaRows, isNotEmpty);
      expect('${pragmaRows.first.values.first}'.trim(), isNotEmpty);

      seedBaseGraph(db);
      ContentUpserter(db).upsertChunk(
        makeChunk(chunkId: 'chunk_sec', title: marker),
      );
      db.close();

      final fileBytes = File(dbPath).readAsBytesSync();
      expect(fileBytes.isNotEmpty, isTrue);
      final sqliteHeader = utf8.encode('SQLite format 3');
      expect(
        _startsWithBytes(fileBytes, sqliteHeader),
        isFalse,
        reason: 'Encrypted SQLCipher file must not start with SQLite plaintext header',
      );
      expect(
        _containsSubsequence(fileBytes, utf8.encode(marker)),
        isFalse,
        reason: 'Encrypted SQLCipher file must not contain plaintext payload marker',
      );

      expect(
        () => AppDatabase.open(
          path: dbPath,
          encryptionKey: 'wrong-key',
          requireEncryption: true,
          factory: const NativeSqlite3DatabaseFactory(),
        ),
        throwsA(isA<DatabaseSecurityException>()),
      );

      final reopened = AppDatabase.open(
        path: dbPath,
        encryptionKey: secretKey,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      addTearDown(reopened.close);
      final row = reopened.select(
        'SELECT title FROM micro_chunks WHERE chunk_id = ?;',
        <Object?>['chunk_sec'],
      ).single;
      expect(row['title'], marker);
    });
  });
}

bool _startsWithBytes(Uint8List haystack, List<int> prefix) {
  if (haystack.length < prefix.length) return false;
  for (int i = 0; i < prefix.length; i++) {
    if (haystack[i] != prefix[i]) return false;
  }
  return true;
}

bool _containsSubsequence(Uint8List haystack, List<int> needle) {
  if (needle.isEmpty || haystack.length < needle.length) return false;
  for (int i = 0; i <= haystack.length - needle.length; i++) {
    bool match = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}

class _NoCipherDatabaseFactory implements DatabaseFactoryPort {
  bool lastDbClosed = false;

  @override
  CommonDatabase openFile(String path) => openInMemory();

  @override
  CommonDatabase openInMemory() {
    lastDbClosed = false;
    return _NoCipherCommonDatabase(
      sqlite3.openInMemory(),
      onClose: () => lastDbClosed = true,
    );
  }
}

class _NoCipherCommonDatabase implements CommonDatabase {
  _NoCipherCommonDatabase(this._delegate, {required this.onClose});

  final CommonDatabase _delegate;
  final void Function() onClose;

  @override
  ResultSet select(String sql, [List<Object?> parameters = const <Object?>[]]) {
    if (sql.toLowerCase().contains('pragma cipher_version')) {
      return ResultSet(const <String>[], null, const <List<Object?>>[]);
    }
    return _delegate.select(sql, parameters);
  }

  @override
  void execute(String sql, [List<Object?> parameters = const <Object?>[]]) {
    if (sql.toLowerCase().startsWith('pragma key')) {
      return;
    }
    _delegate.execute(sql, parameters);
  }

  @override
  void close() {
    onClose();
    _delegate.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
