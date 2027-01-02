import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/fsrs/fsrs6_math.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';

void main() {
  const int t0 = 1700000000;
  final FsrsParameterSet defaultSet = FsrsParameterSet.defaultV1;
  const ReviewEventApplier applier = ReviewEventApplier();

  ReviewEvent makeEvent({
    required String id,
    required String phase,
    required String outcome,
    required int timestampUtc,
    String chunkId = 'chk_1',
    int? fsrsRating,
    int? confidenceLevel,
    int elaborationTimeMs = 4000,
    String deviceId = 'dev_a',
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    return ReviewEvent(
      eventId: id,
      chunkId: chunkId,
      deviceId: deviceId,
      phase: phase,
      outcome: outcome,
      fsrsRating: fsrsRating,
      confidenceLevel: confidenceLevel,
      elaborationTimeMs: elaborationTimeMs,
      paramSetId: defaultSet.paramSetId,
      rawTimestampUtc: timestampUtc,
      timestampUtc: timestampUtc,
      metadata: metadata,
    );
  }

  group('UT-01 FSRS-6 mathematics', () {
    test('defines exact 21 default weights under fsrs6_default_v1', () {
      expect(defaultSet.paramSetId, 'fsrs6_default_v1');
      expect(fsrs6DefaultWeights.length, 21);
      expect(fsrs6DefaultWeights, <double>[
        0.212,
        1.2931,
        2.3065,
        8.2956,
        6.4133,
        0.8334,
        3.0194,
        0.001,
        1.8722,
        0.1666,
        0.796,
        1.4835,
        0.0614,
        0.2629,
        1.6483,
        0.6014,
        1.8729,
        0.5425,
        0.0912,
        0.0658,
        0.1542,
      ]);
    });

    test('enforces exact R(S, S) == 0.90 across stabilities and w20 values', () {
      for (final double w20 in <double>[0.1542, 0.25, 0.50]) {
        final List<double> weights = List<double>.from(fsrs6DefaultWeights);
        weights[20] = w20;
        for (final double s in <double>[0.5, 2.3065, 15.0, 180.0]) {
          final double r = Fsrs6Math.retrievability(s, s, weights);
          expect(r, closeTo(0.90, 1e-12));
        }
      }
    });

    test('inverts interval formula accurately for r in [0.80, 0.95] and bounds out-of-range', () {
      for (final double target in <double>[0.80, 0.85, 0.90, 0.95]) {
        const double stability = 10.0;
        final double interval = Fsrs6Math.nextIntervalDays(
          stability,
          target,
          fsrs6DefaultWeights,
        );
        final double recoveredR = Fsrs6Math.retrievability(
          interval,
          stability,
          fsrs6DefaultWeights,
        );
        expect(recoveredR, closeTo(target, 1e-12));
      }

      expect(
        () => Fsrs6Math.nextIntervalDays(10.0, 0.79, fsrs6DefaultWeights),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => Fsrs6Math.nextIntervalDays(10.0, 0.96, fsrs6DefaultWeights),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('computes same-day, recall (hard penalty / easy bonus) and lapse stability updates', () {
      final double sameDayGood = Fsrs6Math.nextStability(
        elapsedDays: 0.2,
        currentDifficulty: 5.0,
        currentStability: 5.0,
        currentRetrievability: 0.98,
        rating: FsrsRating.good,
        weights: fsrs6DefaultWeights,
      );
      expect(sameDayGood, greaterThanOrEqualTo(5.0));

      final double recallHard = Fsrs6Math.nextStability(
        elapsedDays: 5.0,
        currentDifficulty: 5.0,
        currentStability: 5.0,
        currentRetrievability: 0.90,
        rating: FsrsRating.hard,
        weights: fsrs6DefaultWeights,
      );
      final double recallGood = Fsrs6Math.nextStability(
        elapsedDays: 5.0,
        currentDifficulty: 5.0,
        currentStability: 5.0,
        currentRetrievability: 0.90,
        rating: FsrsRating.good,
        weights: fsrs6DefaultWeights,
      );
      final double recallEasy = Fsrs6Math.nextStability(
        elapsedDays: 5.0,
        currentDifficulty: 5.0,
        currentStability: 5.0,
        currentRetrievability: 0.90,
        rating: FsrsRating.easy,
        weights: fsrs6DefaultWeights,
      );
      expect(recallHard, lessThan(recallGood));
      expect(recallGood, lessThan(recallEasy));

      final double lapse = Fsrs6Math.nextStability(
        elapsedDays: 10.0,
        currentDifficulty: 5.0,
        currentStability: 10.0,
        currentRetrievability: 0.90,
        rating: FsrsRating.again,
        weights: fsrs6DefaultWeights,
      );
      expect(lapse, greaterThanOrEqualTo(0.01));
      expect(lapse, lessThanOrEqualTo(10.0));
    });
  });

  group('UT-01 Cold Start & 10-min learning step', () {
    test('comprehension passed enters IN_SRS with 10-min step without incrementing reps', () {
      final UserProgressState initial = UserProgressState.initial(
        chunkId: 'chk_1',
        paramSetId: defaultSet.paramSetId,
        updatedAtUtc: t0 - 100,
      );

      final UserProgressState afterComp = applier.applyReviewEvent(
        state: initial,
        event: makeEvent(
          id: 'e1',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );

      expect(afterComp.lifecycleState, LifecycleState.inSrs);
      expect(afterComp.learningStepIndex, 0);
      expect(afterComp.reps, 0);
      expect(afterComp.lastReviewUtc, t0);
      expect(afterComp.nextReviewUtc, t0 + 600);
      expect(afterComp.fsrsStability, 0.0);

      // Failed comprehension leaves lifecycleState, reps and nextReviewUtc untouched
      final UserProgressState afterFailedComp = applier.applyReviewEvent(
        state: initial,
        event: makeEvent(
          id: 'e1_fail',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.failed,
          timestampUtc: t0,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(afterFailedComp.lifecycleState, initial.lifecycleState);
      expect(afterFailedComp.reps, 0);
      expect(afterFailedComp.nextReviewUtc, isNull);

      // Rejects non-null fsrsRating in comprehension phase
      expect(
        () => applier.applyReviewEvent(
          state: initial,
          event: makeEvent(
            id: 'e1_bad',
            phase: ReviewPhase.comprehension,
            outcome: ReviewOutcome.passed,
            fsrsRating: FsrsRating.good,
            timestampUtc: t0,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<ArgumentError>()),
      );

      // Passing the 10-min learning step sets learningStepIndex=1, reps=1, interval >= 1 day
      final int t1 = t0 + 600;
      final UserProgressState afterStep = applier.applyReviewEvent(
        state: afterComp,
        event: makeEvent(
          id: 'e2',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          timestampUtc: t1,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );

      expect(afterStep.lifecycleState, LifecycleState.inSrs);
      expect(afterStep.learningStepIndex, 1);
      expect(afterStep.reps, 1);
      expect(afterStep.fsrsStability, closeTo(2.3065, 1e-12));
      expect(afterStep.lastReviewUtc, t1);
      expect(afterStep.nextReviewUtc, isNotNull);
      expect(afterStep.nextReviewUtc!, greaterThanOrEqualTo(t1 + 86400));
    });
  });

  group('UT-04 Leech state machine & no infinite loop', () {
    test('pauses after 4 lapses, rehabilitates cleanly, and never falsely re-pauses on Good', () {
      UserProgressState state = UserProgressState(
        chunkId: 'chk_leech',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.inSrs,
        learningStepIndex: 1,
        fsrsStability: 4.0,
        fsrsDifficulty: 5.0,
        reps: 2,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: t0,
        nextReviewUtc: t0 + 86400 * 4,
        needsRecheck: false,
        updatedAtUtc: t0,
      );

      int ts = t0;
      for (int i = 1; i <= 3; i++) {
        ts += 86400;
        state = applier.applyReviewEvent(
          state: state,
          event: makeEvent(
            id: 'lapse_$i',
            chunkId: 'chk_leech',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.failed,
            fsrsRating: FsrsRating.again,
            timestampUtc: ts,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        );
        expect(state.lifecycleState, LifecycleState.inSrs);
        expect(state.lapsesTotal, i);
        expect(state.lapsesSinceLeech, i);
        expect(state.nextReviewUtc, ts + 600);
      }

      // 4th lapse triggers LEECH_PAUSED
      ts += 86400;
      state = applier.applyReviewEvent(
        state: state,
        event: makeEvent(
          id: 'lapse_4',
          chunkId: 'chk_leech',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.failed,
          fsrsRating: FsrsRating.again,
          timestampUtc: ts,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(state.lifecycleState, LifecycleState.leechPaused);
      expect(state.lapsesTotal, 4);
      expect(state.lapsesSinceLeech, 4);
      expect(state.nextReviewUtc, isNull);

      // Leech rehab resets lapsesSinceLeech to 0 while keeping lapsesTotal == 4
      ts += 3600;
      state = applier.applyReviewEvent(
        state: state,
        event: makeEvent(
          id: 'rehab_1',
          chunkId: 'chk_leech',
          phase: ReviewPhase.leechRehab,
          outcome: ReviewOutcome.passed,
          timestampUtc: ts,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(state.lifecycleState, LifecycleState.inSrs);
      expect(state.learningStepIndex, 0);
      expect(state.lapsesSinceLeech, 0);
      expect(state.lapsesTotal, 4);
      expect(state.nextReviewUtc, ts + 600);

      // Pass learning step and 5 subsequent Good reviews at due date -> reaches MASTERED, never LEECH_PAUSED
      ts += 600;
      state = applier.applyReviewEvent(
        state: state,
        event: makeEvent(
          id: 'post_rehab_step',
          chunkId: 'chk_leech',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          timestampUtc: ts,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(state.lifecycleState, LifecycleState.inSrs);
      expect(state.learningStepIndex, 1);
      expect(state.lapsesTotal, 4);
      expect(state.lapsesSinceLeech, 0);

      for (int i = 1; i <= 5; i++) {
        ts = state.nextReviewUtc!;
        state = applier.applyReviewEvent(
          state: state,
          event: makeEvent(
            id: 'post_rehab_good_$i',
            chunkId: 'chk_leech',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.passed,
            fsrsRating: FsrsRating.good,
            timestampUtc: ts,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        );
        expect(state.lifecycleState, isNot(LifecycleState.leechPaused));
        expect(state.lapsesSinceLeech, 0);
        expect(state.lapsesTotal, 4);
      }
      expect(state.fsrsStability, greaterThanOrEqualTo(21.0));
      expect(state.lifecycleState, LifecycleState.mastered);

      // Even if a state somehow had high lapsesTotal and lapsesSinceLeech, Good never triggers LEECH_PAUSED
      final UserProgressState edgeState = state.copyWith(
        lifecycleState: LifecycleState.inSrs,
        lapsesTotal: 10,
        lapsesSinceLeech: 4,
      );
      final UserProgressState afterGoodOnEdge = applier.applyReviewEvent(
        state: edgeState,
        event: makeEvent(
          id: 'edge_good',
          chunkId: 'chk_leech',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          timestampUtc: ts + 86400,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(afterGoodOnEdge.lifecycleState, isNot(LifecycleState.leechPaused));

      // Calibration failure demotes MASTERED -> IN_SRS with +86400s
      final int calTs = ts + 86400 * 5;
      final UserProgressState demoted = applier.applyReviewEvent(
        state: state,
        event: makeEvent(
          id: 'cal_fail',
          chunkId: 'chk_leech',
          phase: ReviewPhase.calibration,
          outcome: ReviewOutcome.failed,
          timestampUtc: calTs,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(demoted.lifecycleState, LifecycleState.inSrs);
      expect(demoted.lastReviewUtc, calTs);
      expect(demoted.nextReviewUtc, calTs + 86400);
    });
  });

  group('UT-05a Thinking-time protection, determinism & model mapping', () {
    test('elaborationTimeMs never influences Difficulty or Stability', () {
      final UserProgressState base = UserProgressState(
        chunkId: 'chk_think',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.inSrs,
        learningStepIndex: 1,
        fsrsStability: 8.0,
        fsrsDifficulty: 5.2,
        reps: 3,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: t0,
        nextReviewUtc: t0 + 86400 * 8,
        needsRecheck: false,
        updatedAtUtc: t0,
      );

      final UserProgressState fast = applier.applyReviewEvent(
        state: base,
        event: makeEvent(
          id: 'fast',
          chunkId: 'chk_think',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          elaborationTimeMs: 1200,
          timestampUtc: t0 + 86400 * 8,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );

      final UserProgressState slow = applier.applyReviewEvent(
        state: base,
        event: makeEvent(
          id: 'slow',
          chunkId: 'chk_think',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          elaborationTimeMs: 240000,
          timestampUtc: t0 + 86400 * 8,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );

      expect(slow.fsrsStability, fast.fsrsStability);
      expect(slow.fsrsDifficulty, fast.fsrsDifficulty);
      expect(slow.nextReviewUtc, fast.nextReviewUtc);
      expect(slow.reps, fast.reps);
    });

    test('uses strictly event.timestampUtc even in year 2020 without DateTime.now()', () {
      const int year2020 = 1577836800;
      final UserProgressState initial = UserProgressState.initial(
        chunkId: 'chk_2020',
        paramSetId: defaultSet.paramSetId,
        updatedAtUtc: year2020,
      );

      final UserProgressState next = applier.applyReviewEvent(
        state: initial,
        event: makeEvent(
          id: 'e2020',
          chunkId: 'chk_2020',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          timestampUtc: year2020,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );

      expect(next.lastReviewUtc, year2020);
      expect(next.nextReviewUtc, year2020 + 600);
      expect(next.updatedAtUtc, year2020);

      for (final String path in <String>[
        'lib/core/fsrs/fsrs_models.dart',
        'lib/core/fsrs/fsrs6_math.dart',
        'lib/core/fsrs/review_event_applier.dart',
      ]) {
        final File file = File(path);
        expect(file.existsSync(), isTrue);
        expect(file.readAsStringSync().contains('DateTime.now'), isFalse);
      }
    });

    test('serializes models with exact snake_case keys matching schema_v1.dart', () {
      const UserProgressState state = UserProgressState(
        chunkId: 'chk_map',
        paramSetId: 'fsrs6_default_v1',
        lifecycleState: LifecycleState.inSrs,
        learningStepIndex: 1,
        fsrsStability: 6.5,
        fsrsDifficulty: 4.8,
        reps: 2,
        lapsesTotal: 1,
        lapsesSinceLeech: 0,
        lastReviewUtc: t0,
        nextReviewUtc: t0 + 86400,
        needsRecheck: true,
        lastEventId: 'evt_m',
        updatedAtUtc: t0,
      );
      final Map<String, Object?> stateMap = state.toMap();
      expect(stateMap['needs_recheck'], 1);
      expect(stateMap['lapses_since_leech'], 0);
      expect(UserProgressState.fromMap(stateMap), state);

      final ReviewEvent event = makeEvent(
        id: 'evt_m',
        chunkId: 'chk_map',
        phase: ReviewPhase.srsRecall,
        outcome: ReviewOutcome.passed,
        fsrsRating: FsrsRating.good,
        confidenceLevel: 3,
        elaborationTimeMs: 7500,
        timestampUtc: t0,
      );
      final Map<String, Object?> eventMap = event.toMap();
      expect(eventMap['raw_timestamp_utc'], t0);
      expect(eventMap['elaboration_time_ms'], 7500);
      expect(ReviewEvent.fromMap(eventMap), event);

      const MnemonicCardState mnemonic = MnemonicCardState(
        chunkId: 'chk_map',
        selectedConnectionWord: 'Pate',
        customConnectionMd: 'Brücke',
        elaboratedStoryMd: 'Story',
        sensoryTags: <String>['visual', 'taste'],
        deviceId: 'dev_a',
        updatedAtUtc: t0,
      );
      expect(MnemonicCardState.fromMap(mnemonic.toMap()), mnemonic);

      const UserKnowledgeProfile profile = UserKnowledgeProfile(
        profileId: 'local',
        interests: <String>['Kochen'],
        knownLanguages: <String>['de', 'en'],
        weeklyGoalDays: 5,
        weeklyFreezeAvailable: 1,
        dailyBudgetMinutes: 5,
        sensoryMode: 'active',
        targetRetention: 0.90,
        leechResearchOptIn: false,
        updatedAtUtc: t0,
      );
      expect(profile.toMap()['leech_research_opt_in'], 0);
      expect(UserKnowledgeProfile.fromMap(profile.toMap()), profile);

      const StudyNewsItem news = StudyNewsItem(
        newsId: 'n1',
        category: 'research',
        topicTag: 'bdnf',
        title: 'Titel',
        summaryMd: 'Zusammenfassung',
        practiceTakeawayMd: 'Takeaway',
        evidenceLevel: 'human_rct',
        peerReviewed: true,
        citation: 'Ronca et al. 2026',
        sourceUrl: 'https://doi.org/10.1016/j.brainres.2026.150253',
        publishedAtUtc: t0,
      );
      expect(news.toMap()['peer_reviewed'], 1);
      expect(StudyNewsItem.fromMap(news.toMap()), news);
    });
  });

  group('Audit guards: chunkId & lifecycleState transitions', () {
    test('rejects events whose chunkId does not match state.chunkId', () {
      final UserProgressState state = UserProgressState.initial(
        chunkId: 'chunk_a',
        paramSetId: defaultSet.paramSetId,
        updatedAtUtc: t0,
      );

      expect(
        () => applier.applyReviewEvent(
          state: state,
          event: makeEvent(
            id: 'mismatch_evt',
            chunkId: 'chunk_b',
            phase: ReviewPhase.comprehension,
            outcome: ReviewOutcome.passed,
            timestampUtc: t0 + 10,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('blocks resurrecting ARCHIVED cards or bypassing LOCKED/LEECH_PAUSED via invalid transitions', () {
      final UserProgressState archived = UserProgressState.initial(
        chunkId: 'chk_arch',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.archived,
        updatedAtUtc: t0,
      );
      for (final ReviewEvent evt in <ReviewEvent>[
        makeEvent(
          id: 'arch_comp',
          chunkId: 'chk_arch',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0 + 10,
        ),
        makeEvent(
          id: 'arch_rehab',
          chunkId: 'chk_arch',
          phase: ReviewPhase.leechRehab,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0 + 10,
        ),
        makeEvent(
          id: 'arch_srs',
          chunkId: 'chk_arch',
          phase: ReviewPhase.srsRecall,
          outcome: ReviewOutcome.passed,
          fsrsRating: FsrsRating.good,
          timestampUtc: t0 + 10,
        ),
        makeEvent(
          id: 'arch_cal',
          chunkId: 'chk_arch',
          phase: ReviewPhase.calibration,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0 + 10,
        ),
      ]) {
        expect(
          () => applier.applyReviewEvent(
            state: archived,
            event: evt,
            paramSet: defaultSet,
            targetRetention: 0.90,
          ),
          throwsA(isA<StateError>()),
          reason: 'ARCHIVED must reject ${evt.phase}',
        );
      }

      final UserProgressState locked = UserProgressState.initial(
        chunkId: 'chk_lock',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.locked,
        updatedAtUtc: t0,
      );
      expect(
        () => applier.applyReviewEvent(
          state: locked,
          event: makeEvent(
            id: 'lock_comp',
            chunkId: 'chk_lock',
            phase: ReviewPhase.comprehension,
            outcome: ReviewOutcome.passed,
            timestampUtc: t0 + 10,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        () => applier.applyReviewEvent(
          state: locked,
          event: makeEvent(
            id: 'lock_srs',
            chunkId: 'chk_lock',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.passed,
            fsrsRating: FsrsRating.good,
            timestampUtc: t0 + 10,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<StateError>()),
      );

      final UserProgressState leechPaused = UserProgressState(
        chunkId: 'chk_lp',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.leechPaused,
        learningStepIndex: 0,
        fsrsStability: 1.0,
        fsrsDifficulty: 7.0,
        reps: 3,
        lapsesTotal: 4,
        lapsesSinceLeech: 4,
        lastReviewUtc: t0,
        nextReviewUtc: null,
        needsRecheck: false,
        updatedAtUtc: t0,
      );
      expect(
        () => applier.applyReviewEvent(
          state: leechPaused,
          event: makeEvent(
            id: 'lp_srs',
            chunkId: 'chk_lp',
            phase: ReviewPhase.srsRecall,
            outcome: ReviewOutcome.passed,
            fsrsRating: FsrsRating.good,
            timestampUtc: t0 + 600,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        () => applier.applyReviewEvent(
          state: leechPaused,
          event: makeEvent(
            id: 'lp_comp',
            chunkId: 'chk_lp',
            phase: ReviewPhase.comprehension,
            outcome: ReviewOutcome.passed,
            timestampUtc: t0 + 600,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        ),
        throwsA(isA<StateError>()),
      );

      // Established MASTERED / IN_SRS card must not have stability/learningStepIndex wiped by comprehension or optional leech_rehab
      final UserProgressState mastered = UserProgressState(
        chunkId: 'chk_mast',
        paramSetId: defaultSet.paramSetId,
        lifecycleState: LifecycleState.mastered,
        learningStepIndex: 1,
        fsrsStability: 42.0,
        fsrsDifficulty: 3.5,
        reps: 6,
        lapsesTotal: 0,
        lapsesSinceLeech: 0,
        lastReviewUtc: t0,
        nextReviewUtc: t0 + 86400 * 42,
        needsRecheck: false,
        updatedAtUtc: t0,
      );
      final UserProgressState afterExtraComp = applier.applyReviewEvent(
        state: mastered,
        event: makeEvent(
          id: 'mast_comp',
          chunkId: 'chk_mast',
          phase: ReviewPhase.comprehension,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0 + 100,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(afterExtraComp.lifecycleState, LifecycleState.mastered);
      expect(afterExtraComp.learningStepIndex, 1);
      expect(afterExtraComp.fsrsStability, 42.0);
      expect(afterExtraComp.nextReviewUtc, t0 + 86400 * 42);

      final UserProgressState afterExtraStory = applier.applyReviewEvent(
        state: mastered,
        event: makeEvent(
          id: 'mast_rehab',
          chunkId: 'chk_mast',
          phase: ReviewPhase.leechRehab,
          outcome: ReviewOutcome.passed,
          timestampUtc: t0 + 200,
        ),
        paramSet: defaultSet,
        targetRetention: 0.90,
      );
      expect(afterExtraStory.lifecycleState, LifecycleState.mastered);
      expect(afterExtraStory.learningStepIndex, 1);
      expect(afterExtraStory.fsrsStability, 42.0);
      expect(afterExtraStory.nextReviewUtc, t0 + 86400 * 42);
    });
  });

  group('Mastery transition and recall_mode (Teil 3.4)', () {
    const int due = t0 + 86400 * 20;
    const Map<String, Object?> matching = <String, Object?>{
      'recall_mode': 'matching',
    };
    final UserProgressState almostMastered = UserProgressState(
      chunkId: 'chk_1',
      paramSetId: defaultSet.paramSetId,
      lifecycleState: LifecycleState.inSrs,
      learningStepIndex: 1,
      fsrsStability: 20.0,
      fsrsDifficulty: 5.0,
      reps: 3,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: t0,
      nextReviewUtc: due,
      needsRecheck: false,
      updatedAtUtc: t0,
    );

    UserProgressState recall(
      UserProgressState state, {
      int timestampUtc = due,
      int rating = FsrsRating.good,
      Map<String, Object?> metadata = const <String, Object?>{},
    }) =>
        applier.applyReviewEvent(
          state: state,
          event: makeEvent(
            id: 'recall_$timestampUtc',
            phase: ReviewPhase.srsRecall,
            outcome: rating == FsrsRating.again
                ? ReviewOutcome.failed
                : ReviewOutcome.passed,
            fsrsRating: rating,
            timestampUtc: timestampUtc,
            metadata: metadata,
          ),
          paramSet: defaultSet,
          targetRetention: 0.90,
        );

    test('matching keeps the card in IN_SRS and changes all else as usual', () {
      final UserProgressState free = recall(almostMastered);
      final UserProgressState matched =
          recall(almostMastered, metadata: matching);

      expect(free.lifecycleState, LifecycleState.mastered);
      expect(matched.lifecycleState, LifecycleState.inSrs);
      expect(
        matched.copyWith(lifecycleState: LifecycleState.mastered).toMap(),
        free.toMap(),
      );
    });

    test('the next free recall makes up for the withheld transition', () {
      final UserProgressState matched =
          recall(almostMastered, metadata: matching);

      expect(matched.lifecycleState, LifecycleState.inSrs);
      expect(
        recall(matched, timestampUtc: matched.nextReviewUtc!).lifecycleState,
        LifecycleState.mastered,
      );
    });

    test('another recall_mode does not withhold the transition', () {
      expect(
        recall(
          almostMastered,
          metadata: const <String, Object?>{'recall_mode': 'free'},
        ).lifecycleState,
        LifecycleState.mastered,
      );
    });

    test('a mastered card stays MASTERED after matching and drops on Again',
        () {
      final UserProgressState mastered =
          almostMastered.copyWith(lifecycleState: LifecycleState.mastered);

      expect(
        recall(mastered, metadata: matching).lifecycleState,
        LifecycleState.mastered,
      );
      expect(
        recall(mastered, rating: FsrsRating.again, metadata: matching)
            .lifecycleState,
        LifecycleState.inSrs,
      );
    });
  });
}
