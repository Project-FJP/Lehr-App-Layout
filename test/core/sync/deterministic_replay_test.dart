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

  group('UT-05b Deterministic Event Replay & Device-Side Timestamps', () {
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

    test('treats out-of-order offline transitions to LEECH_PAUSED or pre-comprehension srs_recall as deterministic no-ops in replay', () {
      // Case 1: Device A pauses card as LEECH_PAUSED; Device B evaluated Good offline later.
      final List<ReviewEvent> deviceAEvents = <ReviewEvent>[
        makeEvent(
          eventId: '018f0000-0000-7000-8000-000000000101',
          deviceId: 'dev_a',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          rawTs: t0,
        ),
        makeEvent(
          eventId: '018f0000-0000-7000-8000-000000000102',
          deviceId: 'dev_a',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          rawTs: t0 + 600,
        ),
        for (int i = 1; i <= 4; i++)
          makeEvent(
            eventId: '018f0000-0000-7000-8000-00000000010${2 + i}',
            deviceId: 'dev_a',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.failed,
            fsrsRating: FsrsRating.again,
            rawTs: t0 + 86400 * i,
          ),
      ];
      final ReviewEvent devBLateGood = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000201',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 + 86400 * 5,
      );

      final UserProgressState baselineLeech =
          replayEngine.replayChunk(deviceAEvents, paramSets, 0.90);
      expect(baselineLeech.lifecycleState, LifecycleState.leechPaused);

      final List<ReviewEvent> leechOrderAB = <ReviewEvent>[
        ...deviceAEvents,
        devBLateGood,
      ];
      final List<ReviewEvent> leechOrderBA = <ReviewEvent>[
        devBLateGood,
        ...deviceAEvents,
      ];
      final List<ReviewEvent> leechShuffled = <ReviewEvent>[
        deviceAEvents[3],
        devBLateGood,
        deviceAEvents[0],
        deviceAEvents[5],
        deviceAEvents[2],
        deviceAEvents[1],
        deviceAEvents[4],
      ];

      final UserProgressState expectedLeech = baselineLeech.copyWith(
        lastEventId: devBLateGood.eventId,
        updatedAtUtc: devBLateGood.timestampUtc,
      );
      expect(replayEngine.replayChunk(leechOrderAB, paramSets, 0.90), expectedLeech);
      expect(replayEngine.replayChunk(leechOrderBA, paramSets, 0.90), expectedLeech);
      expect(replayEngine.replayChunk(leechShuffled, paramSets, 0.90), expectedLeech);
      expect(expectedLeech.lifecycleState, LifecycleState.leechPaused);
      expect(expectedLeech.lapsesTotal, 4);
      expect(expectedLeech.lapsesSinceLeech, 4);
      expect(expectedLeech.nextReviewUtc, isNull);

      // Case 2: Backward clock places srs_recall before comprehension.
      final ReviewEvent earlySrs = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000301',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 - 100,
      );
      final ReviewEvent comp = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000302',
        deviceId: 'dev_a',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.passed,
        rawTs: t0,
      );
      final UserProgressState expectedAfterComp = UserProgressState(
        chunkId: 'chk_sync',
        paramSetId: FsrsParameterSet.defaultV1.paramSetId,
        lifecycleState: LifecycleState.inSrs,
        learningStepIndex: 0,
        fsrsStability: 0.0,
        fsrsDifficulty: 5.0,
        reps: 0,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: t0,
        nextReviewUtc: t0 + 600,
        needsRecheck: false,
        lastEventId: comp.eventId,
        updatedAtUtc: t0,
      );
      expect(
        replayEngine.replayChunk(<ReviewEvent>[earlySrs, comp], paramSets, 0.90),
        expectedAfterComp,
      );
      expect(
        replayEngine.replayChunk(<ReviewEvent>[comp, earlySrs], paramSets, 0.90),
        expectedAfterComp,
      );

      // Case 3: Replay onto ARCHIVED initialState and comprehension on LEECH_PAUSED are no-ops.
      final UserProgressState archivedInitial = UserProgressState.initial(
        chunkId: 'chk_sync',
        paramSetId: FsrsParameterSet.defaultV1.paramSetId,
        lifecycleState: LifecycleState.archived,
        updatedAtUtc: t0,
      );
      final ReviewEvent archivedRecall = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000401',
        deviceId: 'dev_a',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 + 50,
      );
      expect(
        replayEngine.replayChunk(
          <ReviewEvent>[archivedRecall],
          paramSets,
          0.90,
          initialState: archivedInitial,
        ),
        archivedInitial.copyWith(
          lastEventId: archivedRecall.eventId,
          updatedAtUtc: archivedRecall.timestampUtc,
        ),
      );

      final ReviewEvent compOnLeech = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000000402',
        deviceId: 'dev_b',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.passed,
        rawTs: t0 + 86400 * 6,
      );
      expect(
        replayEngine.replayChunk(
          <ReviewEvent>[...deviceAEvents, compOnLeech],
          paramSets,
          0.90,
        ),
        baselineLeech.copyWith(
          lastEventId: compOnLeech.eventId,
          updatedAtUtc: compOnLeech.timestampUtc,
        ),
      );
    });

    test('fixes event timestampUtc once on writing device and preserves timestamps identically across import orders and duplicates', () {
      // 1. First event of a device keeps rawTimestampUtc verbatim (no anchor clamping).
      expect(
        EventReplayEngine.resolveDeviceEventTimestamp(
          rawTimestampUtc: t0 + 99999,
          prevDeviceTimestampUtc: null,
        ),
        t0 + 99999,
      );

      // 2. Ahead clock (10 days in the future) is kept verbatim at creation.
      const int devBFutureRaw1 = t0 + 86400 * 10;
      final int devBTs1 = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: devBFutureRaw1,
        prevDeviceTimestampUtc: null,
      );
      expect(devBTs1, devBFutureRaw1);

      const int devBFutureRaw2 = t0 + 86400 * 10 + 600;
      final int devBTs2 = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: devBFutureRaw2,
        prevDeviceTimestampUtc: devBTs1,
      );
      expect(devBTs2, devBFutureRaw2);

      // 3. Backward clock jump increments in 1-second steps until raw clock catches up.
      const int prevA = t0 + 5000;
      final int aTs1 = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: t0 + 1000,
        prevDeviceTimestampUtc: prevA,
      );
      expect(aTs1, t0 + 5001);

      final int aTs2 = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: t0 + 1000,
        prevDeviceTimestampUtc: aTs1,
      );
      expect(aTs2, t0 + 5002);

      final int aTs3 = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: t0 + 5001,
        prevDeviceTimestampUtc: aTs2,
      );
      expect(aTs3, t0 + 5003);

      final int aTsCatchUp = EventReplayEngine.resolveDeviceEventTimestamp(
        rawTimestampUtc: t0 + 6000,
        prevDeviceTimestampUtc: aTs3,
      );
      expect(aTsCatchUp, t0 + 6000);

      // 4. Segment import preserves timestampUtc and rawTimestampUtc verbatim,
      // ignores existing eventIds, and deduplicates duplicates within a segment.
      final ReviewEvent devAComp = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000001001',
        deviceId: 'dev_a',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.passed,
        rawTs: t0 + 1000,
        ts: aTs1,
      );
      final ReviewEvent devAStep = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000001002',
        deviceId: 'dev_a',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: t0 + 1000,
        ts: aTs2,
      );
      final ReviewEvent devACompTamperedDup = makeEvent(
        eventId: devAComp.eventId,
        deviceId: 'dev_a',
        phase: ReviewPhase.comprehension,
        outcome: ReviewOutcome.failed,
        rawTs: t0 + 999999,
        ts: t0 + 999999,
      );
      final ReviewEvent devBRecall1 = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000002001',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        rawTs: devBFutureRaw1,
        ts: devBTs1,
      );
      final ReviewEvent devBRecall2 = makeEvent(
        eventId: '018f0000-0000-7000-8000-000000002002',
        deviceId: 'dev_b',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.easy,
        rawTs: devBFutureRaw2,
        ts: devBTs2,
      );

      final List<ReviewEvent> importedWithExisting =
          EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[
          devACompTamperedDup,
          devBRecall1,
          devBRecall1.copyWith(rawTimestampUtc: 1, timestampUtc: 1),
          devBRecall2,
        ],
        existingEventIds: <String>{devAComp.eventId},
      );
      expect(importedWithExisting, <ReviewEvent>[devBRecall1, devBRecall2]);
      expect(importedWithExisting[0].rawTimestampUtc, devBFutureRaw1);
      expect(importedWithExisting[0].timestampUtc, devBTs1);
      expect(importedWithExisting[1].rawTimestampUtc, devBFutureRaw2);
      expect(importedWithExisting[1].timestampUtc, devBTs2);

      // 5. Identical FSRS state across A->B, B->A, and duplicated imports.
      final List<ReviewEvent> storeAB = <ReviewEvent>[];
      final Set<String> seenAB = <String>{};
      for (final ReviewEvent e in EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[devAComp, devAStep],
        existingEventIds: seenAB,
      )) {
        seenAB.add(e.eventId);
        storeAB.add(e);
      }
      for (final ReviewEvent e in EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[devBRecall1, devBRecall2],
        existingEventIds: seenAB,
      )) {
        seenAB.add(e.eventId);
        storeAB.add(e);
      }

      final List<ReviewEvent> storeBA = <ReviewEvent>[];
      final Set<String> seenBA = <String>{};
      for (final ReviewEvent e in EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[devBRecall1, devBRecall2],
        existingEventIds: seenBA,
      )) {
        seenBA.add(e.eventId);
        storeBA.add(e);
      }
      for (final ReviewEvent e in EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[devAComp, devAStep],
        existingEventIds: seenBA,
      )) {
        seenBA.add(e.eventId);
        storeBA.add(e);
      }
      // Double import must not append or alter existing entries.
      final List<ReviewEvent> duplicateImport =
          EventReplayEngine.importSegmentEvents(
        incomingEvents: <ReviewEvent>[devACompTamperedDup, devAStep, devBRecall1, devBRecall2],
        existingEventIds: seenBA,
      );
      expect(duplicateImport, isEmpty);

      final UserProgressState stateAB =
          replayEngine.replayChunk(storeAB, paramSets, 0.90);
      final UserProgressState stateBA =
          replayEngine.replayChunk(storeBA, paramSets, 0.90);
      final UserProgressState stateDouble = replayEngine.replayChunk(
        <ReviewEvent>[...storeBA, ...storeAB, devACompTamperedDup],
        paramSets,
        0.90,
      );

      expect(stateBA, stateAB);
      expect(stateDouble, stateAB);
      expect(stateAB.fsrsStability, greaterThan(0.0));
      expect(stateAB.nextReviewUtc, greaterThan(devBTs2));
      expect(stateAB.lastReviewUtc, devBTs2);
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
