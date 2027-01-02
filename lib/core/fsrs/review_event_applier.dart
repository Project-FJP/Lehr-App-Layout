import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs6_math.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';

/// Deterministic, clock-free state transition engine for [ReviewEvent]s.
///
/// Strictly forbids reading the wall clock; every timestamp comes from
/// `event.timestampUtc` (Unix-Epoch seconds UTC). `event.elaborationTimeMs`
/// never influences difficulty or stability.
class ReviewEventApplier {
  const ReviewEventApplier();

  static const int learningStepSeconds = 600;
  static const int secondsPerDay = 86400;
  static const int leechPauseThreshold = 4;
  static const double masteryStabilityDays = 21.0;
  static const int masteryMinReps = 4;

  /// Metadata key for how the learner recalled the card. With the value
  /// [recallModeMatching] a recall never promotes a card to `MASTERED`.
  static const String recallModeKey = 'recall_mode';
  static const String recallModeMatching = 'matching';

  /// Applies a single [event] onto [state] using [paramSet] and [targetRetention].
  ///
  /// When [strictLifecycleGuards] is `false` (used during canonical offline
  /// replay), disallowed lifecycle transitions are treated as deterministic
  /// no-ops that only advance `lastEventId` and `updatedAtUtc`. Structural
  /// errors (`chunkId` mismatch, unknown `phase`, invalid `fsrsRating`) always
  /// throw [ArgumentError].
  UserProgressState applyReviewEvent({
    required UserProgressState state,
    required ReviewEvent event,
    required FsrsParameterSet paramSet,
    required double targetRetention,
    bool strictLifecycleGuards = true,
  }) {
    if (event.chunkId != state.chunkId) {
      throw ArgumentError(
        'Event chunkId (${event.chunkId}) does not match state chunkId '
        '(${state.chunkId}).',
      );
    }

    final int ts = event.timestampUtc;

    switch (event.phase) {
      case ReviewPhase.comprehension:
        if (event.fsrsRating != null) {
          throw ArgumentError(
            'comprehension phase requires fsrsRating == null.',
          );
        }
        if (state.lifecycleState == LifecycleState.archived) {
          if (strictLifecycleGuards) {
            throw StateError(
              'Cannot apply ${event.phase} event to ARCHIVED chunk ${state.chunkId}.',
            );
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        if (event.outcome == ReviewOutcome.passed) {
          if (state.lifecycleState == LifecycleState.locked ||
              state.lifecycleState == LifecycleState.leechPaused) {
            if (strictLifecycleGuards) {
              throw StateError(
                'Cannot start comprehension on ${state.lifecycleState} chunk '
                '${state.chunkId}.',
              );
            }
            return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
          }
          final bool isColdStart =
              state.lifecycleState == LifecycleState.introduced ||
                  (state.lifecycleState == LifecycleState.inSrs &&
                      state.learningStepIndex == 0 &&
                      state.reps == 0);
          if (isColdStart) {
            return state.copyWith(
              lifecycleState: LifecycleState.inSrs,
              learningStepIndex: 0,
              lastReviewUtc: ts,
              nextReviewUtc: ts + learningStepSeconds,
              lastEventId: event.eventId,
              updatedAtUtc: ts,
            );
          }
          return state.copyWith(
            lastEventId: event.eventId,
            updatedAtUtc: ts,
          );
        }
        return state.copyWith(
          lastEventId: event.eventId,
          updatedAtUtc: ts,
        );

      case ReviewPhase.srsRecall:
        final int? rating = event.fsrsRating;
        if (event.outcome == ReviewOutcome.skipped) {
          if (rating != null &&
              (rating < FsrsRating.again || rating > FsrsRating.easy)) {
            throw ArgumentError.value(
              rating,
              'event.fsrsRating',
              'srs_recall phase requires fsrsRating in 1..4 when provided.',
            );
          }
          if (state.lifecycleState == LifecycleState.archived) {
            if (strictLifecycleGuards) {
              throw StateError(
                'Cannot apply ${event.phase} event to ARCHIVED chunk ${state.chunkId}.',
              );
            }
            return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        if (rating == null || rating < FsrsRating.again || rating > FsrsRating.easy) {
          throw ArgumentError.value(
            rating,
            'event.fsrsRating',
            'srs_recall phase requires fsrsRating in 1..4.',
          );
        }
        if (state.lifecycleState == LifecycleState.archived) {
          if (strictLifecycleGuards) {
            throw StateError(
              'Cannot apply ${event.phase} event to ARCHIVED chunk ${state.chunkId}.',
            );
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        if (state.lifecycleState != LifecycleState.inSrs &&
            state.lifecycleState != LifecycleState.mastered) {
          if (strictLifecycleGuards) {
            throw StateError(
              'Cannot apply srs_recall to ${state.lifecycleState} chunk '
              '${state.chunkId}.',
            );
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        return _applySrsRecall(
          state: state,
          event: event,
          rating: rating,
          paramSet: paramSet,
          targetRetention: targetRetention,
        );

      case ReviewPhase.leechRehab:
        if (event.fsrsRating != null) {
          throw ArgumentError(
            'leech_rehab phase requires fsrsRating == null.',
          );
        }
        if (state.lifecycleState == LifecycleState.archived) {
          if (strictLifecycleGuards) {
            throw StateError(
              'Cannot apply ${event.phase} event to ARCHIVED chunk ${state.chunkId}.',
            );
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        if (event.outcome == ReviewOutcome.passed &&
            state.lifecycleState == LifecycleState.leechPaused) {
          return state.copyWith(
            lifecycleState: LifecycleState.inSrs,
            lapsesSinceLeech: 0,
            learningStepIndex: 0,
            lastReviewUtc: ts,
            nextReviewUtc: ts + learningStepSeconds,
            lastEventId: event.eventId,
            updatedAtUtc: ts,
          );
        }
        return state.copyWith(
          lastEventId: event.eventId,
          updatedAtUtc: ts,
        );

      case ReviewPhase.calibration:
        if (event.fsrsRating != null) {
          throw ArgumentError(
            'calibration phase requires fsrsRating == null.',
          );
        }
        if (state.lifecycleState == LifecycleState.archived) {
          if (strictLifecycleGuards) {
            throw StateError(
              'Cannot apply ${event.phase} event to ARCHIVED chunk ${state.chunkId}.',
            );
          }
          return state.copyWith(lastEventId: event.eventId, updatedAtUtc: ts);
        }
        if (event.outcome == ReviewOutcome.failed) {
          final bool wasMastered =
              state.lifecycleState == LifecycleState.mastered;
          return state.copyWith(
            lifecycleState:
                wasMastered ? LifecycleState.inSrs : state.lifecycleState,
            lastReviewUtc: ts,
            nextReviewUtc: wasMastered ? ts + secondsPerDay : state.nextReviewUtc,
            lastEventId: event.eventId,
            updatedAtUtc: ts,
          );
        }
        if (event.outcome == ReviewOutcome.passed) {
          return state.copyWith(
            lastReviewUtc: ts,
            lastEventId: event.eventId,
            updatedAtUtc: ts,
          );
        }
        return state.copyWith(
          lastEventId: event.eventId,
          updatedAtUtc: ts,
        );

      default:
        throw ArgumentError.value(
          event.phase,
          'event.phase',
          'Unknown review phase.',
        );
    }
  }

  UserProgressState _applySrsRecall({
    required UserProgressState state,
    required ReviewEvent event,
    required int rating,
    required FsrsParameterSet paramSet,
    required double targetRetention,
  }) {
    final int ts = event.timestampUtc;

    if (state.learningStepIndex == 0) {
      if (rating >= FsrsRating.hard) {
        final double initialS =
            Fsrs6Math.initialStability(rating, paramSet.weights);
        final double initialD =
            Fsrs6Math.initialDifficulty(rating, paramSet.weights);
        final double intervalDays = math.max(
          1.0,
          Fsrs6Math.nextIntervalDays(initialS, targetRetention, paramSet.weights),
        );
        return state.copyWith(
          paramSetId: paramSet.paramSetId,
          lifecycleState: LifecycleState.inSrs,
          learningStepIndex: 1,
          fsrsStability: initialS,
          fsrsDifficulty: initialD,
          reps: state.reps + 1,
          lastReviewUtc: ts,
          nextReviewUtc: ts + (intervalDays * secondsPerDay).round(),
          needsRecheck: false,
          lastEventId: event.eventId,
          updatedAtUtc: ts,
        );
      }

      // Again (1) during learning step: keep step index 0 and count leech lapse.
      final int nextLapsesTotal = state.lapsesTotal + 1;
      final int nextLapsesSinceLeech = state.lapsesSinceLeech + 1;
      final bool pauseAsLeech = nextLapsesSinceLeech >= leechPauseThreshold;

      return state.copyWith(
        paramSetId: paramSet.paramSetId,
        lifecycleState: pauseAsLeech
            ? LifecycleState.leechPaused
            : LifecycleState.inSrs,
        learningStepIndex: 0,
        lapsesTotal: nextLapsesTotal,
        lapsesSinceLeech: nextLapsesSinceLeech,
        lastReviewUtc: ts,
        nextReviewUtc: pauseAsLeech ? null : ts + learningStepSeconds,
        clearNextReviewUtc: pauseAsLeech,
        needsRecheck: false,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      );
    }

    // Regular SRS recall (learningStepIndex >= 1).
    final double elapsedDays = state.lastReviewUtc == null
        ? 0.0
        : math.max(0.0, (ts - state.lastReviewUtc!) / secondsPerDay.toDouble());
    final double currentS = math.max(Fsrs6Math.minStability, state.fsrsStability);
    final double currentR =
        Fsrs6Math.retrievability(elapsedDays, currentS, paramSet.weights);
    final double newD =
        Fsrs6Math.nextDifficulty(state.fsrsDifficulty, rating, paramSet.weights);
    final double newS = Fsrs6Math.nextStability(
      elapsedDays: elapsedDays,
      currentDifficulty: state.fsrsDifficulty,
      currentStability: currentS,
      currentRetrievability: currentR,
      rating: rating,
      weights: paramSet.weights,
    );

    if (rating == FsrsRating.again) {
      final int nextLapsesTotal = state.lapsesTotal + 1;
      final int nextLapsesSinceLeech = state.lapsesSinceLeech + 1;
      final bool pauseAsLeech = nextLapsesSinceLeech >= leechPauseThreshold;
      return state.copyWith(
        paramSetId: paramSet.paramSetId,
        lifecycleState: pauseAsLeech
            ? LifecycleState.leechPaused
            : LifecycleState.inSrs,
        fsrsStability: newS,
        fsrsDifficulty: newD,
        lapsesTotal: nextLapsesTotal,
        lapsesSinceLeech: nextLapsesSinceLeech,
        lastReviewUtc: ts,
        nextReviewUtc: pauseAsLeech ? null : ts + learningStepSeconds,
        clearNextReviewUtc: pauseAsLeech,
        needsRecheck: false,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      );
    }

    // Hard (2) / Good (3) / Easy (4): never mutate lapses or check LEECH_PAUSED.
    final int nextReps = state.reps + 1;
    final double intervalDays = math.max(
      1.0,
      Fsrs6Math.nextIntervalDays(newS, targetRetention, paramSet.weights),
    );
    final bool promoteToMastered =
        state.lifecycleState == LifecycleState.inSrs &&
            newS >= masteryStabilityDays &&
            nextReps >= masteryMinReps &&
            rating >= FsrsRating.good &&
            event.metadata[recallModeKey] != recallModeMatching;

    return state.copyWith(
      paramSetId: paramSet.paramSetId,
      lifecycleState:
          promoteToMastered ? LifecycleState.mastered : state.lifecycleState,
      fsrsStability: newS,
      fsrsDifficulty: newD,
      reps: nextReps,
      lastReviewUtc: ts,
      nextReviewUtc: ts + (intervalDays * secondsPerDay).round(),
      needsRecheck: false,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    );
  }
}
