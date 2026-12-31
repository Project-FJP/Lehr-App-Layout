import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/sync/encrypted_segment_codec.dart';
import 'package:lernapp/core/sync/event_replay_engine.dart';
import 'package:lernapp/core/sync/mnemonic_merger.dart';
import 'package:uuid/uuid.dart';

void main() {
  const int t0 = 1700000000;
  const Uuid uuid = Uuid();
  final Map<String, FsrsParameterSet> paramSets = <String, FsrsParameterSet>{
    FsrsParameterSet.defaultV1.paramSetId: FsrsParameterSet.defaultV1,
  };
  const EventReplayEngine replayEngine = EventReplayEngine();

  ReviewEvent makeEvent({
    required String eventId,
    required String deviceId,
    required String phase,
    required String outcome,
    required int rawTs,
    int? ts,
    int? fsrsRating,
    String chunkId = 'chk_sync',
    int elaborationTimeMs = 3500,
  }) {
    return ReviewEvent(
      eventId: eventId,
      chunkId: chunkId,
      deviceId: deviceId,
      phase: phase,
      outcome: outcome,
      fsrsRating: fsrsRating,
      elaborationTimeMs: elaborationTimeMs,
      paramSetId: FsrsParameterSet.defaultV1.paramSetId,
      rawTimestampUtc: rawTs,
      timestampUtc: ts ?? rawTs,
    );
  }

  group('UT-05b Deterministic Event Replay & Clock-Drift Clamping', () {
    test('replays historical 20-day chain independently of wall clock and deduplicates UUIDv7 IDs', () {
      final String e1 = uuid.v7();
      final String e2 = uuid.v7();
      final String e3 = uuid.v7();
      final String e4 = uuid.v7();

      final List<ReviewEvent> events = <ReviewEvent>[
        makeEvent(
          eventId: e1,
          deviceId: 'dev_a',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          rawTs: t0,
        ),
        makeEvent(
          eventId: e2,
          deviceId: 'dev_a',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          rawTs: t0 + 600,
        ),
        makeEvent(
          eventId: e3,
          deviceId: 'dev_a',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          rawTs: t0 + 86400 * 5,
        ),
        makeEvent(
          eventId: e4,
          deviceId: 'dev_a',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.easy,
          rawTs: t0 + 86400 * 20,
        ),
      ];

      final UserProgressState baseline =
          replayEngine.replayChunk(events, paramSets, 0.90);
      final UserProgressState withDuplicates = replayEngine.replayChunk(
        <ReviewEvent>[...events, events[1], events[3], events[0]],
        paramSets,
        0.90,
      );

      expect(withDuplicates, baseline);
      expect(baseline.lifecycleState, LifecycleState.inSrs);
      expect(baseline.reps, 3);
      expect(baseline.lastReviewUtc, t0 + 86400 * 20);
      expect(baseline.nextReviewUtc, greaterThan(t0 + 86400 * 20));
      expect(baseline.lastEventId, e4);
    });

    test('produces identical state for out-of-order multi-device merge with canonical tie-breaks', () {
      final ReviewEvent eComp = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000001',
        deviceId: 'dev_a',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.passed,
        rawTs: t0,
      );
      final ReviewEvent eStep = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000002',
        deviceId: 'dev_a',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 + 600,
      );
      // Same timestampUtc across two devices -> deviceId ASC ('dev_a' before 'dev_b')
      final ReviewEvent eTieDevA = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000009',
        deviceId: 'dev_a',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.failed,
        fsrsRating: FsrsRating.again,
        rawTs: t0 + 86400 * 3,
      );
      final ReviewEvent eTieDevB = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000003',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.easy,
        rawTs: t0 + 86400 * 3,
      );
      // Same timestampUtc and deviceId -> eventId ASC
      final ReviewEvent eSameId1 = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000010',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.hard,
        rawTs: t0 + 86400 * 6,
      );
      final ReviewEvent eSameId2 = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000011',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 + 86400 * 6,
      );

      final List<ReviewEvent> orderAB = <ReviewEvent>[
        eComp,
        eStep,
        eTieDevA,
        eTieDevB,
        eSameId1,
        eSameId2,
      ];
      final List<ReviewEvent> orderBA = <ReviewEvent>[
        eTieDevB,
        eSameId2,
        eComp,
        eSameId1,
        eTieDevA,
        eStep,
      ];
      final List<ReviewEvent> orderShuffled = <ReviewEvent>[
        eSameId1,
        eTieDevA,
        eStep,
        eComp,
        eSameId2,
        eTieDevB,
      ];

      final UserProgressState stateAB =
          replayEngine.replayChunk(orderAB, paramSets, 0.90);
      final UserProgressState stateBA =
          replayEngine.replayChunk(orderBA, paramSets, 0.90);
      final UserProgressState stateShuffled =
          replayEngine.replayChunk(orderShuffled, paramSets, 0.90);

      expect(stateBA, stateAB);
      expect(stateShuffled, stateAB);
      expect(stateAB.lastEventId, eSameId2.eventId);
    });

    test('clamps future clock drift (> +300s) and non-monotonic timestamps while preserving rawTimestampUtc', () {
      const int anchor = t0 + 1000;
      final List<ReviewEvent> rawSegment = <ReviewEvent>[
        // First event exceeds anchor + 300 -> clamped to anchor
        makeEvent(
          eventId: 'e1',
          deviceId: 'dev_future',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          rawTs: anchor + 9999,
        ),
        // Subsequent event goes backward (<= prev) -> max(prev + 1, min(raw, anchor))
        makeEvent(
          eventId: 'e2',
          deviceId: 'dev_future',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          rawTs: anchor - 500,
        ),
        // Separate device within tolerance (== anchor + 300) -> untouched
        makeEvent(
          eventId: 'e3',
          deviceId: 'dev_ok',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          rawTs: anchor + 300,
        ),
        // Subsequent event on dev_ok jumps > anchor + 300 -> clamped to max(prev + 1, anchor)
        makeEvent(
          eventId: 'e4',
          deviceId: 'dev_ok',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          rawTs: anchor + 5000,
        ),
      ];

      final List<ReviewEvent> clamped =
          EventReplayEngine.clampSegmentClockDrift(
        segmentEvents: rawSegment,
        syncAnchorUtc: anchor,
      );

      expect(clamped[0].rawTimestampUtc, anchor + 9999);
      expect(clamped[0].timestampUtc, anchor);

      expect(clamped[1].rawTimestampUtc, anchor - 500);
      expect(clamped[1].timestampUtc, anchor + 1);

      expect(clamped[2].rawTimestampUtc, anchor + 300);
      expect(clamped[2].timestampUtc, anchor + 300);

      expect(clamped[3].rawTimestampUtc, anchor + 5000);
      expect(clamped[3].timestampUtc, anchor + 301);
    });
  });

  group('UT-05b EncryptedSegmentCodec (AES-256-GCM & Append-Only)', () {
    test('roundtrips encrypted segment files, hides plaintext, rejects tampering/wrong key/traversal/overwrite', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('lernapp_sync_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final List<int> key = List<int>.generate(32, (int i) => i + 1);
      final List<int> wrongKey = List<int>.generate(32, (int i) => i + 2);
      const EncryptedSegmentCodec codec = EncryptedSegmentCodec();

      final SyncSegment segment = SyncSegment(
        deviceId: 'dev_alpha_1',
        sequenceNumber: 7,
        createdAtUtc: t0,
        events: <ReviewEvent>[
          makeEvent(
            eventId: uuid.v7(),
            deviceId: 'dev_alpha_1',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.passed,
            fsrsRating: FsrsRating.good,
            rawTs: t0,
          ),
        ],
        mnemonicUpdates: const <MnemonicCardState>[
          MnemonicCardState(
            chunkId: 'chk_sync',
            selectedConnectionWord: 'Geheimwort_Klartext',
            customConnectionMd: 'Private Brücke',
            deviceId: 'dev_alpha_1',
            updatedAtUtc: t0,
          ),
        ],
      );

      expect(
        segment.relativeFilePath,
        '_lernapp_sync/dev_alpha_1_7.enc',
      );

      final File file = await codec.writeSegmentFile(
        rootDirPath: root.path,
        segment: segment,
        secretKeyBytes: key,
      );
      expect(file.existsSync(), isTrue);

      final Uint8List diskBytes = file.readAsBytesSync();
      expect(
        utf8.decode(diskBytes, allowMalformed: true).contains('Geheimwort_Klartext'),
        isFalse,
      );

      final SyncSegment decoded = await codec.readSegmentFile(
        filePath: file.path,
        secretKeyBytes: key,
      );
      expect(decoded.deviceId, segment.deviceId);
      expect(decoded.sequenceNumber, segment.sequenceNumber);
      expect(decoded.createdAtUtc, segment.createdAtUtc);
      expect(decoded.events, segment.events);
      expect(decoded.mnemonicUpdates, segment.mnemonicUpdates);

      // Append-only protection: refuse overwriting existing segment
      await expectLater(
        () => codec.writeSegmentFile(
          rootDirPath: root.path,
          segment: segment,
          secretKeyBytes: key,
        ),
        throwsA(isA<SegmentCodecException>()),
      );

      // Wrong key fails deterministically
      await expectLater(
        () => codec.readSegmentFile(
          filePath: file.path,
          secretKeyBytes: wrongKey,
        ),
        throwsA(isA<SegmentCodecException>()),
      );

      // Single bit flip fails GCM authentication
      final Uint8List flipped = Uint8List.fromList(diskBytes);
      flipped[flipped.length - 1] ^= 0x01;
      await expectLater(
        () => codec.decode(flipped, secretKeyBytes: key),
        throwsA(isA<SegmentCodecException>()),
      );

      // Path traversal in deviceId is rejected
      final SyncSegment evil = SyncSegment(
        deviceId: '../evil',
        sequenceNumber: 1,
        createdAtUtc: t0,
        events: const <ReviewEvent>[],
        mnemonicUpdates: const <MnemonicCardState>[],
      );
      await expectLater(
        () => codec.writeSegmentFile(
          rootDirPath: root.path,
          segment: evil,
          secretKeyBytes: key,
        ),
        throwsA(isA<SegmentCodecException>()),
      );
    });
  });

  group('UT-05b MnemonicMerger (LWW + lossless history)', () {
    test('resolves conflicts deterministically and persists winner and history in SQLite', () {
      int histSeq = 0;
      final MnemonicMerger merger = MnemonicMerger(
        generateHistoryId: () => 'hist_${++histSeq}',
      );

      const MnemonicCardState older = MnemonicCardState(
        chunkId: 'chk_m',
        selectedConnectionWord: 'Alt',
        customConnectionMd: 'Alte Brücke',
        sensoryTags: <String>['visual'],
        deviceId: 'dev_z',
        updatedAtUtc: t0,
      );
      const MnemonicCardState newer = MnemonicCardState(
        chunkId: 'chk_m',
        selectedConnectionWord: 'Neu',
        customConnectionMd: 'Neue Brücke',
        sensoryTags: <String>['visual', 'sound'],
        deviceId: 'dev_a',
        updatedAtUtc: t0 + 10,
      );

      final MnemonicMergeResult result = merger.mergePair(
        current: older,
        incoming: newer,
        archivedAtUtc: t0 + 20,
      );
      expect(result.winner, newer);
      expect(result.archivedLoser, isNotNull);
      expect(result.archivedLoser!.archiveReason, 'lww_conflict');
      expect(result.archivedLoser!.selectedConnectionWord, 'Alt');
      expect(result.archivedLoser!.deviceId, 'dev_z');

      // Tie-break on equal updatedAtUtc: lexicographically greater deviceId wins
      const MnemonicCardState tieA = MnemonicCardState(
        chunkId: 'chk_m',
        selectedConnectionWord: 'VonA',
        deviceId: 'dev_a',
        updatedAtUtc: t0 + 50,
      );
      const MnemonicCardState tieB = MnemonicCardState(
        chunkId: 'chk_m',
        selectedConnectionWord: 'VonB',
        deviceId: 'dev_b',
        updatedAtUtc: t0 + 50,
      );
      final MnemonicMergeResult tieAB = merger.mergePair(
        current: tieA,
        incoming: tieB,
        archivedAtUtc: t0 + 60,
      );
      final MnemonicMergeResult tieBA = merger.mergePair(
        current: tieB,
        incoming: tieA,
        archivedAtUtc: t0 + 60,
      );
      expect(tieAB.winner, tieB);
      expect(tieBA.winner, tieB);
      expect(tieAB.archivedLoser!.selectedConnectionWord, 'VonA');
      expect(tieBA.archivedLoser!.selectedConnectionWord, 'VonA');

      // Identical state produces no history entry
      final MnemonicMergeResult identicalResult = merger.mergePair(
        current: newer,
        incoming: newer,
        archivedAtUtc: t0 + 70,
      );
      expect(identicalResult.winner, newer);
      expect(identicalResult.archivedLoser, isNull);

      // Verify exact schema compatibility against in-memory AppDatabase
      final AppDatabase db = AppDatabase.open(
        inMemory: true,
        requireEncryption: false,
        factory: const InMemoryDatabaseFactory(),
      );
      addTearDown(db.close);
      db.execute(
        '''
        INSERT INTO domains (domain_id, title, description, language_code, version, created_at_utc, updated_at_utc)
        VALUES ('d1', 'Spanisch', 'Desc', 'es', '1.0.0', ?, ?);
        ''',
        <Object?>[t0, t0],
      );
      db.execute(
        '''
        INSERT INTO modules (module_id, domain_id, title, description, sort_order, updated_at_utc)
        VALUES ('m1', 'd1', 'Mod', 'Desc', 1, ?);
        ''',
        <Object?>[t0],
      );
      db.execute(
        '''
        INSERT INTO concept_nodes (concept_id, module_id, title, summary_md, sort_order, status, updated_at_utc)
        VALUES ('c1', 'm1', 'Con', 'Sum', 1, 'active', ?);
        ''',
        <Object?>[t0],
      );
      db.execute(
        '''
        INSERT INTO micro_chunks (
          chunk_id, concept_id, module_id, title, explanation_md, context_md,
          example_connections_json, sensory_cues_json, content_version, content_hash,
          status, updated_at_utc
        ) VALUES ('chk_m', 'c1', 'm1', 't', 'e', 'c', '[]', '[]', '1.0.0',
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa', 'active', ?);
        ''',
        <Object?>[t0],
      );

      final Map<String, Object?> wMap = result.winner.toMap();
      db.execute(
        '''
        INSERT INTO mnemonic_card_state (
          chunk_id, selected_connection_word, custom_connection_md,
          elaborated_story_md, sensory_tags_json, device_id, updated_at_utc
        ) VALUES (?, ?, ?, ?, ?, ?, ?);
        ''',
        <Object?>[
          wMap['chunk_id'],
          wMap['selected_connection_word'],
          wMap['custom_connection_md'],
          wMap['elaborated_story_md'],
          wMap['sensory_tags_json'],
          wMap['device_id'],
          wMap['updated_at_utc'],
        ],
      );
      final Map<String, Object?> hMap = result.archivedLoser!.toMap();
      db.execute(
        '''
        INSERT INTO mnemonic_card_history (
          history_id, chunk_id, selected_connection_word, custom_connection_md,
          elaborated_story_md, sensory_tags_json, device_id, updated_at_utc,
          archived_at_utc, archive_reason
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        ''',
        <Object?>[
          hMap['history_id'],
          hMap['chunk_id'],
          hMap['selected_connection_word'],
          hMap['custom_connection_md'],
          hMap['elaborated_story_md'],
          hMap['sensory_tags_json'],
          hMap['device_id'],
          hMap['updated_at_utc'],
          hMap['archived_at_utc'],
          hMap['archive_reason'],
        ],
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

    test('lib/core/sync contains zero DateTime.now() calls', () {
      for (final String path in <String>[
        'lib/core/sync/event_replay_engine.dart',
        'lib/core/sync/encrypted_segment_codec.dart',
        'lib/core/sync/mnemonic_merger.dart',
      ]) {
        final File file = File(path);
        expect(file.existsSync(), isTrue);
        expect(file.readAsStringSync().contains('DateTime.now'), isFalse);
      }
    });
  });
}
