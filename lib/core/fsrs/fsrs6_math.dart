import 'dart:math' as math;

/// Identifier of the built-in FSRS-6 default weight preset.
const String fsrs6DefaultParamSetId = 'fsrs6_default_v1';

/// Default FSRS-6 weights (`w[0]..w[20]`) matching SPEC_V4.md Teil 3.4 verbatim.
const List<double> fsrs6DefaultWeights = <double>[
  0.212, // w0:  S0(Again)
  1.2931, // w1:  S0(Hard)
  2.3065, // w2:  S0(Good)
  8.2956, // w3:  S0(Easy)
  6.4133, // w4:  D0 Basis
  0.8334, // w5:  D0 Skalierung
  3.0194, // w6:  Difficulty-Delta
  0.001, // w7:  Mean-Reversion-Gewicht
  1.8722, // w8:  Recall-Stabilitätsfaktor (exp)
  0.1666, // w9:  Stabilitäts-Dämpfungsexponent
  0.796, // w10: Retrievability-Einfluss (Recall)
  1.4835, // w11: Lapse-Basis
  0.0614, // w12: Lapse-Difficulty-Exponent
  0.2629, // w13: Lapse-Stability-Exponent
  1.6483, // w14: Lapse-Retrievability-Einfluss
  0.6014, // w15: Hard-Penalty
  1.8729, // w16: Easy-Bonus
  0.5425, // w17: Same-Day-Basis
  0.0912, // w18: Same-Day-Offset
  0.0658, // w19: Same-Day-Stabilitäts-Exponent
  0.1542, // w20: Power-Law-Vergessenskurven-Decay
];

/// Pure, clock-free FSRS-6 mathematics matching SPEC_V4.md Teil 3.4.
abstract final class Fsrs6Math {
  static const int expectedWeightCount = 21;
  static const double minStability = 0.01;
  static const double minDifficulty = 1.0;
  static const double maxDifficulty = 10.0;
  static const double minTargetRetention = 0.80;
  static const double maxTargetRetention = 0.95;

  static void _validateWeights(List<double> weights) {
    if (weights.length != expectedWeightCount) {
      throw ArgumentError.value(
        weights.length,
        'weights.length',
        'FSRS-6 requires exactly $expectedWeightCount weights.',
      );
    }
    if (weights[20] <= 0.0) {
      throw ArgumentError.value(weights[20], 'weights[20]', 'Must be > 0.');
    }
  }

  static void _validateRating(int rating) {
    if (rating < 1 || rating > 4) {
      throw ArgumentError.value(rating, 'rating', 'Must be in range 1..4.');
    }
  }

  /// Coupled curve factor enforcing `R(S, S) == 0.90` exactly.
  static double decayFactor(double w20) {
    if (w20 <= 0.0) {
      throw ArgumentError.value(w20, 'w20', 'Must be > 0.');
    }
    return math.pow(0.9, -1.0 / w20).toDouble() - 1.0;
  }

  /// Power-law forgetting curve `R(t, S) = (1 + factor * (t / S))^-w20`.
  static double retrievability(
    double elapsedDays,
    double stability,
    List<double> weights,
  ) {
    _validateWeights(weights);
    final double safeElapsed = math.max(0.0, elapsedDays);
    final double safeStability = math.max(minStability, stability);
    final double w20 = weights[20];
    final double factor = decayFactor(w20);
    return math
        .pow(1.0 + factor * (safeElapsed / safeStability), -w20)
        .toDouble();
  }

  /// Inverted interval `I(S, r) = (S / factor) * (r^(-1/w20) - 1)` for `r` in `[0.80, 0.95]`.
  static double nextIntervalDays(
    double stability,
    double targetRetention,
    List<double> weights,
  ) {
    _validateWeights(weights);
    if (targetRetention < minTargetRetention ||
        targetRetention > maxTargetRetention) {
      throw ArgumentError.value(
        targetRetention,
        'targetRetention',
        'Must be within [$minTargetRetention, $maxTargetRetention].',
      );
    }
    final double safeStability = math.max(minStability, stability);
    final double w20 = weights[20];
    final double factor = decayFactor(w20);
    return (safeStability / factor) *
        (math.pow(targetRetention, -1.0 / w20).toDouble() - 1.0);
  }

  /// Initial stability `S0(G) = w[G - 1]`.
  static double initialStability(int rating, List<double> weights) {
    _validateWeights(weights);
    _validateRating(rating);
    return math.max(minStability, weights[rating - 1]);
  }

  /// Initial difficulty `D0(G) = clamp(w4 - exp(w5 * (G - 1)) + 1, 1, 10)`.
  static double initialDifficulty(int rating, List<double> weights) {
    _validateWeights(weights);
    _validateRating(rating);
    final double raw =
        weights[4] - math.exp(weights[5] * (rating - 1)) + 1.0;
    return raw.clamp(minDifficulty, maxDifficulty).toDouble();
  }

  /// Difficulty update with linear damping and mean reversion toward `D0(4)`.
  static double nextDifficulty(
    double currentDifficulty,
    int rating,
    List<double> weights,
  ) {
    _validateWeights(weights);
    _validateRating(rating);
    final double deltaD = -weights[6] * (rating - 3);
    final double damped =
        currentDifficulty + deltaD * ((10.0 - currentDifficulty) / 9.0);
    final double d0Easy = initialDifficulty(4, weights);
    final double reverted = weights[7] * d0Easy + (1.0 - weights[7]) * damped;
    return reverted.clamp(minDifficulty, maxDifficulty).toDouble();
  }

  /// Same-day stability update (`elapsedDays < 1.0`).
  static double nextSameDayStability(
    double currentStability,
    int rating,
    List<double> weights,
  ) {
    _validateWeights(weights);
    _validateRating(rating);
    final double safeS = math.max(minStability, currentStability);
    double sInc = math.exp(weights[17] * (rating - 3 + weights[18])) *
        math.pow(safeS, -weights[19]).toDouble();
    if (rating >= 3) {
      sInc = math.max(1.0, sInc);
    }
    return math.max(minStability, safeS * sInc);
  }

  /// Recall stability update (`elapsedDays >= 1.0`, `rating` in `{2, 3, 4}`).
  static double nextRecallStability(
    double currentDifficulty,
    double currentStability,
    double currentRetrievability,
    int rating,
    List<double> weights,
  ) {
    _validateWeights(weights);
    _validateRating(rating);
    if (rating == 1) {
      throw ArgumentError.value(rating, 'rating', 'Use nextForgetStability for rating 1.');
    }
    final double safeS = math.max(minStability, currentStability);
    final double hardPenalty = rating == 2 ? weights[15] : 1.0;
    final double easyBonus = rating == 4 ? weights[16] : 1.0;
    final double factor = math.exp(weights[8]) *
        (11.0 - currentDifficulty) *
        math.pow(safeS, -weights[9]).toDouble() *
        (math.exp(weights[10] * (1.0 - currentRetrievability)) - 1.0) *
        hardPenalty *
        easyBonus;
    return math.max(minStability, safeS * (factor + 1.0));
  }

  /// Forget / lapse stability update (`elapsedDays >= 1.0`, `rating == 1`).
  static double nextForgetStability(
    double currentDifficulty,
    double currentStability,
    double currentRetrievability,
    List<double> weights,
  ) {
    _validateWeights(weights);
    final double safeS = math.max(minStability, currentStability);
    final double safeD = currentDifficulty.clamp(minDifficulty, maxDifficulty).toDouble();
    final double sForget = weights[11] *
        math.pow(safeD, -weights[12]).toDouble() *
        (math.pow(safeS + 1.0, weights[13]).toDouble() - 1.0) *
        math.exp(weights[14] * (1.0 - currentRetrievability));
    return math.max(minStability, math.min(sForget, safeS));
  }

  /// Dispatches to same-day, forget, or recall stability update.
  static double nextStability({
    required double elapsedDays,
    required double currentDifficulty,
    required double currentStability,
    required double currentRetrievability,
    required int rating,
    required List<double> weights,
  }) {
    _validateWeights(weights);
    _validateRating(rating);
    if (elapsedDays < 1.0) {
      return nextSameDayStability(currentStability, rating, weights);
    }
    if (rating == 1) {
      return nextForgetStability(
        currentDifficulty,
        currentStability,
        currentRetrievability,
        weights,
      );
    }
    return nextRecallStability(
      currentDifficulty,
      currentStability,
      currentRetrievability,
      rating,
      weights,
    );
  }
}
