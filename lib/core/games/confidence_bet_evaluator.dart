import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';

/// How well the learner's confidence fits the actual answers.
class CalibrationResult {
  const CalibrationResult({
    required this.delta,
    required this.sampleSize,
    required this.shouldTriggerCalibrationCheck,
  });

  /// Expected minus actual accuracy, positive for overconfidence. `0` without
  /// any rated bet.
  final double delta;

  /// Number of bets behind [delta].
  final int sampleSize;
  final bool shouldTriggerCalibrationCheck;
}

/// Confidence bets according to SPEC_V4.md Teil 2.4.
class ConfidenceBetEvaluator {
  const ConfidenceBetEvaluator({
    this.windowSize = defaultWindowSize,
    this.minSampleSize = defaultMinSampleSize,
  });

  static const int defaultWindowSize = 20;
  static const int defaultMinSampleSize = 5;
  static const double overconfidenceThreshold = 0.12;
  static const int sureConfidence = 3;

  /// Absorbs rounding errors, so that a delta of exactly `+0.12` stays below
  /// the trigger.
  static const double _tolerance = 1e-9;

  /// How many of the latest bets count.
  final int windowSize;

  /// Fewer bets never trigger a check.
  final int minSampleSize;

  /// Expected accuracy for [confidence] `1` (guessed), `2` (unsure) and `3`
  /// (sure).
  static double expectedAccuracy(int confidence) => switch (confidence) {
        1 => 0.33,
        2 => 0.66,
        sureConfidence => 0.95,
        _ => throw ArgumentError.value(
            confidence,
            'confidence',
            'Must be 1, 2 or 3.',
          ),
      };

  /// Lowers `Easy (4)` to `Good (3)` unless the learner was sure.
  static int capRating({required int rating, required int? confidence}) =>
      rating == FsrsRating.easy && confidence != sureConfidence
          ? FsrsRating.good
          : rating;

  /// Rolling calibration over the latest [windowSize] bets in [events].
  ///
  /// Skipped events and events without a confidence level are no bets. The
  /// order of [events] does not matter.
  CalibrationResult evaluate(Iterable<ReviewEvent> events) {
    final List<ReviewEvent> bets = <ReviewEvent>[
      for (final ReviewEvent event in events)
        if (event.confidenceLevel != null &&
            event.outcome != ReviewOutcome.skipped)
          event,
    ]..sort(_byTime);
    final Iterable<ReviewEvent> latest =
        bets.skip(math.max(0, bets.length - windowSize));
    if (latest.isEmpty) {
      return const CalibrationResult(
        delta: 0,
        sampleSize: 0,
        shouldTriggerCalibrationCheck: false,
      );
    }
    double expected = 0;
    int hits = 0;
    for (final ReviewEvent event in latest) {
      expected += expectedAccuracy(event.confidenceLevel!);
      if (_isHit(event)) hits++;
    }
    final double delta = (expected - hits) / latest.length;
    return CalibrationResult(
      delta: delta,
      sampleSize: latest.length,
      shouldTriggerCalibrationCheck: latest.length >= minSampleSize &&
          delta > overconfidenceThreshold + _tolerance,
    );
  }

  static bool _isHit(ReviewEvent event) {
    final int? rating = event.fsrsRating;
    return rating == null
        ? event.outcome == ReviewOutcome.passed
        : rating >= FsrsRating.hard;
  }

  static int _byTime(ReviewEvent a, ReviewEvent b) {
    final int byTime = a.timestampUtc.compareTo(b.timestampUtc);
    return byTime != 0 ? byTime : a.eventId.compareTo(b.eventId);
  }
}
