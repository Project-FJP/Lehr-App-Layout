import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs6_math.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/session/brain_warmup_catalog.dart';

/// A chunk that may be planned, together with its learning state.
class SessionCandidate {
  const SessionCandidate({
    required this.progress,
    required this.conceptId,
    required this.moduleId,
    required this.estimatedSeconds,
    this.taskId,
    this.hasMemoryPairs = false,
    this.sortOrder = 0,
  });

  final UserProgressState progress;
  final String conceptId;
  final String moduleId;

  /// `task_variants.estimated_seconds` of the recall task. Leech rehab and new
  /// chunks use the fixed durations of [SessionQueueBuilder] instead.
  final int estimatedSeconds;
  final String? taskId;

  /// Whether the chunk has `memory_pairs` and may join a bundled memory board.
  final bool hasMemoryPairs;

  /// Curriculum position used to order new chunks.
  final int sortOrder;

  String get chunkId => progress.chunkId;
}

/// Kinds of planned queue entries, declared in planning order.
enum SessionItemKind {
  brainWarmup,
  learningStep,
  deepMatchMemory,
  srsRecall,
  leechRehab,
  newChunk,
}

/// One planned queue entry.
class SessionQueueItem {
  const SessionQueueItem({
    required this.kind,
    required this.estimatedSeconds,
    this.chunkIds = const <String>[],
    this.conceptId,
    this.taskId,
  });

  final SessionItemKind kind;
  final int estimatedSeconds;

  /// Empty for the warm-up, six ids for a memory board, otherwise one id.
  final List<String> chunkIds;

  /// Set for single-card entries only.
  final String? conceptId;
  final String? taskId;
}

/// Planned session. [totalSeconds] never exceeds [budgetSeconds].
class SessionQueue {
  const SessionQueue({
    required this.items,
    required this.budgetSeconds,
    required this.overdueSeconds,
  });

  final List<SessionQueueItem> items;
  final int budgetSeconds;

  /// Estimated time of all due SRS and mastered cards, including those that did not fit.
  final int overdueSeconds;

  int get totalSeconds => items.fold<int>(
        0,
        (int sum, SessionQueueItem item) => sum + item.estimatedSeconds,
      );

  /// While `true`, no new chunks are planned.
  bool get hasHeavyBacklog => overdueSeconds > 2 * budgetSeconds;
}

/// Deterministic, clock-free session planner according to SPEC_V4.md Teil 2.7.
class SessionQueueBuilder {
  const SessionQueueBuilder();

  static const Set<int> allowedBudgetMinutes = <int>{2, 5, 10};
  static const int memoryBundleSize = 6;
  static const int memoryBundleSeconds = 105;
  static const int leechRehabSeconds = 65;
  static const int newChunkSeconds = 85;
  static const int maxConceptRun = 2;
  static const double rescueWindowFloor = 0.70;

  /// `nextReviewUtc` is rounded to whole seconds, so a card that just became
  /// due can sit marginally above the target retention.
  static const double _retentionTolerance = 1e-6;

  /// Plans a session for [nowUtc] from [candidates].
  ///
  /// Set [includeWarmup] to `false` when today's warm-up is done or skipped.
  /// The result does not depend on the order of [candidates].
  SessionQueue build({
    required int budgetMinutes,
    required int nowUtc,
    required double targetRetention,
    required List<SessionCandidate> candidates,
    required Map<String, FsrsParameterSet> paramSetMap,
    required bool includeWarmup,
  }) {
    _validate(budgetMinutes, targetRetention, candidates);

    final List<SessionCandidate> dueLearningSteps = <SessionCandidate>[];
    final List<SessionCandidate> dueSrs = <SessionCandidate>[];
    final List<SessionCandidate> leeches = <SessionCandidate>[];
    final List<SessionCandidate> newChunks = <SessionCandidate>[];
    for (final SessionCandidate candidate in candidates) {
      final UserProgressState progress = candidate.progress;
      final int? nextReviewUtc = progress.nextReviewUtc;
      switch (progress.lifecycleState) {
        case LifecycleState.inSrs || LifecycleState.mastered:
          if (nextReviewUtc != null && nextReviewUtc <= nowUtc) {
            (progress.learningStepIndex == 0 ? dueLearningSteps : dueSrs)
                .add(candidate);
          }
        case LifecycleState.leechPaused:
          leeches.add(candidate);
        case LifecycleState.introduced:
          newChunks.add(candidate);
      }
    }

    dueLearningSteps.sort(
      (SessionCandidate a, SessionCandidate b) => _firstNonZero(<int>[
        a.progress.nextReviewUtc!.compareTo(b.progress.nextReviewUtc!),
        a.chunkId.compareTo(b.chunkId),
      ]),
    );
    leeches.sort(
      (SessionCandidate a, SessionCandidate b) => _firstNonZero(<int>[
        a.progress.updatedAtUtc.compareTo(b.progress.updatedAtUtc),
        a.chunkId.compareTo(b.chunkId),
      ]),
    );
    newChunks.sort(
      (SessionCandidate a, SessionCandidate b) => _firstNonZero(<int>[
        a.sortOrder.compareTo(b.sortOrder),
        a.chunkId.compareTo(b.chunkId),
      ]),
    );
    final List<SessionCandidate> prioritizedSrs =
        _prioritizeSrs(dueSrs, nowUtc, targetRetention, paramSetMap);

    final int budgetSeconds = budgetMinutes * 60;
    final int overdueSeconds = dueSrs.fold<int>(
      0,
      (int sum, SessionCandidate c) => sum + c.estimatedSeconds,
    );
    final _QueuePlan plan = _QueuePlan(budgetSeconds);

    if (includeWarmup) {
      plan.add(
        const SessionQueueItem(
          kind: SessionItemKind.brainWarmup,
          estimatedSeconds: BrainWarmup.estimatedSeconds,
        ),
      );
    }

    plan.addSingles(
      dueLearningSteps,
      SessionItemKind.learningStep,
      (SessionCandidate c) => c.estimatedSeconds,
    );

    if (plan.remainingSeconds >= memoryBundleSeconds) {
      final List<SessionCandidate> bundle = _findMemoryBundle(prioritizedSrs);
      if (bundle.isNotEmpty) {
        plan.add(
          SessionQueueItem(
            kind: SessionItemKind.deepMatchMemory,
            estimatedSeconds: memoryBundleSeconds,
            chunkIds: List<String>.unmodifiable(
              bundle.map((SessionCandidate c) => c.chunkId),
            ),
          ),
        );
        prioritizedSrs.removeWhere(bundle.contains);
      }
    }
    plan.addSingles(
      prioritizedSrs,
      SessionItemKind.srsRecall,
      (SessionCandidate c) => c.estimatedSeconds,
    );

    plan.addSingles(
      leeches.take(1).toList(),
      SessionItemKind.leechRehab,
      (_) => leechRehabSeconds,
    );

    if (overdueSeconds <= 2 * budgetSeconds) {
      plan.addSingles(
        newChunks,
        SessionItemKind.newChunk,
        (_) => newChunkSeconds,
      );
    }

    return SessionQueue(
      items: List<SessionQueueItem>.unmodifiable(plan.items),
      budgetSeconds: budgetSeconds,
      overdueSeconds: overdueSeconds,
    );
  }

  static void _validate(
    int budgetMinutes,
    double targetRetention,
    List<SessionCandidate> candidates,
  ) {
    if (!allowedBudgetMinutes.contains(budgetMinutes)) {
      throw ArgumentError.value(
        budgetMinutes,
        'budgetMinutes',
        'Must be one of $allowedBudgetMinutes.',
      );
    }
    if (!(targetRetention >= Fsrs6Math.minTargetRetention &&
        targetRetention <= Fsrs6Math.maxTargetRetention)) {
      throw ArgumentError.value(
        targetRetention,
        'targetRetention',
        'Must be within [${Fsrs6Math.minTargetRetention}, '
            '${Fsrs6Math.maxTargetRetention}].',
      );
    }
    final Set<String> seen = <String>{};
    for (final SessionCandidate candidate in candidates) {
      if (candidate.estimatedSeconds <= 0) {
        throw ArgumentError.value(
          candidate.estimatedSeconds,
          'estimatedSeconds',
          'Must be > 0 for ${candidate.chunkId}.',
        );
      }
      if (!seen.add(candidate.chunkId)) {
        throw ArgumentError('Duplicate candidate ${candidate.chunkId}.');
      }
    }
  }

  /// Rescue window first (closest to target), then critical cards (most stable
  /// first), then cards still above the target retention.
  static List<SessionCandidate> _prioritizeSrs(
    List<SessionCandidate> due,
    int nowUtc,
    double targetRetention,
    Map<String, FsrsParameterSet> paramSetMap,
  ) {
    final List<(SessionCandidate, int, double)> ranked =
        <(SessionCandidate, int, double)>[
      for (final SessionCandidate candidate in due)
        _rank(candidate, nowUtc, targetRetention, paramSetMap),
    ]..sort(
            (
              (SessionCandidate, int, double) a,
              (SessionCandidate, int, double) b,
            ) =>
                _firstNonZero(<int>[
              a.$2.compareTo(b.$2),
              a.$3.compareTo(b.$3),
              a.$1.chunkId.compareTo(b.$1.chunkId),
            ]),
          );
    return <SessionCandidate>[
      for (final (SessionCandidate candidate, _, _) in ranked) candidate,
    ];
  }

  static (SessionCandidate, int, double) _rank(
    SessionCandidate candidate,
    int nowUtc,
    double targetRetention,
    Map<String, FsrsParameterSet> paramSetMap,
  ) {
    final UserProgressState progress = candidate.progress;
    final FsrsParameterSet? paramSet = paramSetMap[progress.paramSetId];
    if (paramSet == null) {
      throw StateError(
        'Missing FsrsParameterSet for paramSetId: ${progress.paramSetId}',
      );
    }
    final double elapsedDays = progress.lastReviewUtc == null
        ? 0.0
        : math.max(0.0, (nowUtc - progress.lastReviewUtc!) / 86400.0);
    final double r = Fsrs6Math.retrievability(
      elapsedDays,
      progress.fsrsStability,
      paramSet.weights,
    );
    if (r < rescueWindowFloor) {
      return (candidate, 1, -progress.fsrsStability);
    }
    if (r <= targetRetention + _retentionTolerance) {
      return (candidate, 0, (targetRetention - r).abs());
    }
    return (candidate, 2, r);
  }

  /// Six most urgent compatible cards of the most urgent module that has six.
  static List<SessionCandidate> _findMemoryBundle(
    List<SessionCandidate> prioritized,
  ) {
    final Map<String, List<SessionCandidate>> byModule =
        <String, List<SessionCandidate>>{};
    for (final SessionCandidate candidate in prioritized) {
      if (candidate.hasMemoryPairs) {
        byModule
            .putIfAbsent(candidate.moduleId, () => <SessionCandidate>[])
            .add(candidate);
      }
    }
    for (final List<SessionCandidate> group in byModule.values) {
      if (group.length >= memoryBundleSize) {
        return group.sublist(0, memoryBundleSize);
      }
    }
    return const <SessionCandidate>[];
  }

  static int _firstNonZero(List<int> comparisons) =>
      comparisons.firstWhere((int c) => c != 0, orElse: () => 0);
}

/// Mutable planning state: remaining budget and the current concept run.
class _QueuePlan {
  _QueuePlan(this.remainingSeconds);

  int remainingSeconds;
  final List<SessionQueueItem> items = <SessionQueueItem>[];

  void add(SessionQueueItem item) {
    items.add(item);
    remainingSeconds -= item.estimatedSeconds;
  }

  /// Adds every entry of [pool] that fits, in order. An entry that would be the
  /// third in a row of its concept waits while another concept still fits.
  void addSingles(
    List<SessionCandidate> pool,
    SessionItemKind kind,
    int Function(SessionCandidate) secondsOf,
  ) {
    final List<SessionCandidate> open = pool.toList();
    while (true) {
      open.removeWhere(
        (SessionCandidate c) => secondsOf(c) > remainingSeconds,
      );
      if (open.isEmpty) return;
      final String? blocked = _conceptAtRunLimit();
      final int index =
          open.indexWhere((SessionCandidate c) => c.conceptId != blocked);
      final SessionCandidate next = open.removeAt(math.max(0, index));
      add(
        SessionQueueItem(
          kind: kind,
          estimatedSeconds: secondsOf(next),
          chunkIds: List<String>.unmodifiable(<String>[next.chunkId]),
          conceptId: next.conceptId,
          taskId: next.taskId,
        ),
      );
    }
  }

  String? _conceptAtRunLimit() {
    const int run = SessionQueueBuilder.maxConceptRun;
    if (items.length < run) return null;
    final String? last = items.last.conceptId;
    final bool atLimit = items
        .sublist(items.length - run)
        .every((SessionQueueItem item) => item.conceptId == last);
    return atLimit ? last : null;
  }
}
