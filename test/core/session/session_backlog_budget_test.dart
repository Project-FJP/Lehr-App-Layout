import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/fsrs/fsrs6_math.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/session/brain_warmup_catalog.dart';
import 'package:lernapp/core/session/dag_validator.dart';
import 'package:lernapp/core/session/sensory_cue_resolver.dart';
import 'package:lernapp/core/session/session_queue_builder.dart';

const int _now = 1700000000;
const int _day = 86400;
const SessionQueueBuilder _builder = SessionQueueBuilder();

/// Days after which a card of [stability] has dropped to retrievability [r].
double _daysUntil(double r, double stability) {
  double low = 0;
  double high = stability * 1e6;
  for (int i = 0; i < 200; i++) {
    final double mid = (low + high) / 2;
    if (Fsrs6Math.retrievability(mid, stability, fsrs6DefaultWeights) > r) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low;
}

SessionCandidate _card(
  String id, {
  String state = LifecycleState.inSrs,
  int step = 1,
  double r = 0.85,
  double stability = 1.0,
  int? dueAt = _now,
  int seconds = 20,
  String? concept,
  String module = 'm1',
  bool memory = false,
  int sortOrder = 0,
  int updatedAt = 0,
}) {
  return SessionCandidate(
    progress: UserProgressState(
      chunkId: id,
      paramSetId: fsrs6DefaultParamSetId,
      lifecycleState: state,
      learningStepIndex: step,
      fsrsStability: stability,
      fsrsDifficulty: 5,
      reps: 1,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: _now - (_daysUntil(r, stability) * _day).round(),
      nextReviewUtc: dueAt,
      needsRecheck: false,
      updatedAtUtc: updatedAt,
    ),
    conceptId: concept ?? 'concept_$id',
    moduleId: module,
    estimatedSeconds: seconds,
    hasMemoryPairs: memory,
    sortOrder: sortOrder,
  );
}

SessionQueue _build(
  List<SessionCandidate> candidates, {
  int minutes = 5,
  double retention = 0.90,
  bool warmup = false,
}) {
  return _builder.build(
    budgetMinutes: minutes,
    nowUtc: _now,
    targetRetention: retention,
    candidates: candidates,
    paramSetMap: <String, FsrsParameterSet>{
      fsrs6DefaultParamSetId: FsrsParameterSet.defaultV1,
    },
    includeWarmup: warmup,
  );
}

List<String> _ids(SessionQueue queue) =>
    queue.items.expand((SessionQueueItem i) => i.chunkIds).toList();

List<SessionItemKind> _kinds(SessionQueue queue) =>
    queue.items.map((SessionQueueItem i) => i.kind).toList();

ConceptPrerequisite _edge(String concept, String prerequisite) =>
    ConceptPrerequisite(
      conceptId: concept,
      prerequisiteConceptId: prerequisite,
    );

void main() {
  group('DagValidator', () {
    const DagValidator validator = DagValidator();

    test('accepts an acyclic graph and orders prerequisites first', () {
      final DagValidationResult result = validator.validate(
        conceptIds: <String>['a', 'b', 'c', 'd'],
        prerequisites: <ConceptPrerequisite>[
          _edge('a', 'b'),
          _edge('a', 'c'),
          _edge('b', 'd'),
          _edge('c', 'd'),
        ],
      );
      expect(result.isValid, isTrue);
      expect(result.topologicalOrder, <String>['d', 'b', 'c', 'a']);
    });

    test('rejects self references, missing nodes and cycles of any depth', () {
      final DagValidationResult result = validator.validate(
        conceptIds: <String>['a', 'b', 'c', 'd', 'e'],
        prerequisites: <ConceptPrerequisite>[
          _edge('c', 'a'),
          _edge('b', 'c'),
          _edge('a', 'b'),
          _edge('d', 'd'),
          _edge('e', 'ghost'),
        ],
      );
      expect(result.isValid, isFalse);
      expect(result.topologicalOrder, isEmpty);
      expect(result.issues.map((DagIssue i) => i.toString()), <String>[
        'selfReference: d',
        'missingNode: e -> ghost',
        'cycle: a -> b -> c -> a',
      ]);
    });

    test('reports the same issues for every edge order', () {
      final List<ConceptPrerequisite> edges = <ConceptPrerequisite>[
        _edge('a', 'b'),
        _edge('b', 'a'),
        _edge('c', 'd'),
        _edge('d', 'c'),
        _edge('b', 'c'),
      ];
      List<String> issues(Iterable<ConceptPrerequisite> e) => validator
          .validate(conceptIds: <String>['d', 'a', 'c', 'b'], prerequisites: e)
          .issues
          .map((DagIssue i) => i.toString())
          .toList();
      expect(issues(edges), hasLength(2));
      expect(issues(edges.reversed), issues(edges));
    });

    test('handles very deep chains and detects a cycle at their end', () {
      const int depth = 20000;
      final List<String> ids =
          List<String>.generate(depth, (int i) => 'n${100000 + i}');
      final List<ConceptPrerequisite> chain = <ConceptPrerequisite>[
        for (int i = 0; i + 1 < depth; i++) _edge(ids[i], ids[i + 1]),
      ];
      expect(
        validator.validate(conceptIds: ids, prerequisites: chain).isValid,
        isTrue,
      );
      final DagValidationResult cyclic = validator.validate(
        conceptIds: ids,
        prerequisites: <ConceptPrerequisite>[
          ...chain,
          _edge(ids.last, ids.first),
        ],
      );
      expect(cyclic.issues.single.type, DagIssueType.cycle);
      expect(cyclic.issues.single.conceptIds, hasLength(depth + 1));
    });

    test('unlocks a concept only when all prerequisites are learned', () {
      Map<String, String> unlock(String b, String c) =>
          validator.unlockConcepts(
            conceptIds: <String>['a', 'b', 'c'],
            prerequisites: <ConceptPrerequisite>[
              _edge('a', 'b'),
              _edge('a', 'c'),
            ],
            conceptStates: <String, String>{'b': b, 'c': c},
          );
      expect(
        unlock(LifecycleState.inSrs, LifecycleState.mastered)['a'],
        LifecycleState.introduced,
      );
      for (final String state in <String>[
        LifecycleState.locked,
        LifecycleState.introduced,
        LifecycleState.leechPaused,
        LifecycleState.archived,
      ]) {
        expect(
          unlock(LifecycleState.inSrs, state)['a'],
          LifecycleState.locked,
          reason: state,
        );
      }
      final Map<String, String> roots =
          unlock(LifecycleState.locked, LifecycleState.mastered);
      expect(roots['b'], LifecycleState.introduced);
      expect(roots['c'], LifecycleState.mastered);
    });
  });

  group('UT-02 SessionQueueBuilder', () {
    test('plans all kinds in the required order', () {
      final SessionQueue queue = _build(
        <SessionCandidate>[
          _card('new', state: LifecycleState.introduced, dueAt: null),
          _card('leech', state: LifecycleState.leechPaused, dueAt: null),
          _card('srs'),
          for (int i = 0; i < 6; i++) _card('mem$i', memory: true, r: 0.88),
          _card('step', step: 0),
        ],
        minutes: 10,
        warmup: true,
      );
      expect(_kinds(queue), SessionItemKind.values);
      expect(queue.totalSeconds, 30 + 20 + 105 + 20 + 65 + 85);
    });

    test('plans due mastered cards like due SRS cards', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        _card('srs', r: 0.80, seconds: 30),
        _card('mastered', state: LifecycleState.mastered, r: 0.89, seconds: 40),
      ]);
      expect(
        queue.items.map((SessionQueueItem i) => (i.kind, i.chunkIds.single)),
        <(SessionItemKind, String)>[
          (SessionItemKind.srsRecall, 'mastered'),
          (SessionItemKind.srsRecall, 'srs'),
        ],
      );
      expect(queue.overdueSeconds, 70);
    });

    test('ignores cards that are not due, locked or archived', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        _card('future', dueAt: _now + 1),
        _card('future_step', step: 0, dueAt: _now + 1),
        _card('locked', state: LifecycleState.locked),
        _card(
          'future_mastered',
          state: LifecycleState.mastered,
          dueAt: _now + 1,
        ),
        _card('archived', state: LifecycleState.archived),
      ]);
      expect(queue.items, isEmpty);
      expect(queue.overdueSeconds, 0);
    });

    test('never exceeds 120, 300 or 600 seconds and uses real task times', () {
      for (final int minutes in <int>[2, 5, 10]) {
        final SessionQueue queue = _build(
          <SessionCandidate>[
            for (int i = 0; i < 60; i++)
              _card('c${i.toString().padLeft(2, '0')}', seconds: 13 + i % 29),
          ],
          minutes: minutes,
          warmup: true,
        );
        expect(queue.budgetSeconds, minutes * 60);
        expect(queue.totalSeconds, lessThanOrEqualTo(minutes * 60));
        expect(queue.totalSeconds, greaterThan(minutes * 60 - 13));
      }
    });

    test('skips a task that is too long and continues with a shorter one', () {
      final SessionQueue queue = _build(
        <SessionCandidate>[
          _card('long', r: 0.89, seconds: 200),
          _card('short', r: 0.80, seconds: 40),
        ],
        minutes: 2,
      );
      expect(_ids(queue), <String>['short']);
    });

    test('plans zero new chunks only above twice the budget', () {
      // The backlog card does not fit in 120 s, so a missing new chunk can only
      // come from the backlog rule and not from a used-up budget.
      final SessionQueue heavy = _build(
        <SessionCandidate>[
          _card('huge', seconds: 241),
          _card('new', state: LifecycleState.introduced, dueAt: null),
        ],
        minutes: 2,
      );
      expect(heavy.hasHeavyBacklog, isTrue);
      expect(heavy.items, isEmpty);

      final SessionQueue atLimit = _build(
        <SessionCandidate>[
          _card('huge', seconds: 240),
          _card('new', state: LifecycleState.introduced, dueAt: null),
        ],
        minutes: 2,
      );
      expect(atLimit.hasHeavyBacklog, isFalse);
      expect(_kinds(atLimit), <SessionItemKind>[SessionItemKind.newChunk]);
    });

    test('sorts rescue window, then critical by stability, then the rest', () {
      final SessionQueue queue = _build(
        <SessionCandidate>[
          _card('above_high', r: 0.99),
          _card('above_low', r: 0.93),
          _card('critical_weak', r: 0.60, stability: 2),
          _card('critical_strong', r: 0.40, stability: 40),
          _card('rescue_far', r: 0.71),
          _card('rescue_near', r: 0.89),
          _card('rescue_mid', r: 0.80),
        ],
        minutes: 10,
      );
      expect(_ids(queue), <String>[
        'rescue_near',
        'rescue_mid',
        'rescue_far',
        'critical_strong',
        'critical_weak',
        'above_low',
        'above_high',
      ]);
    });

    test('treats a card that just became due as rescue window', () {
      for (final double retention in <double>[0.80, 0.90, 0.95]) {
        for (final double stability in <double>[1.3, 2.3065, 8.2956, 57.1]) {
          final int interval = (Fsrs6Math.nextIntervalDays(
                    stability,
                    retention,
                    fsrs6DefaultWeights,
                  ) *
                  _day)
              .round();
          final SessionCandidate fresh = SessionCandidate(
            progress: _card('fresh', stability: stability)
                .progress
                .copyWith(lastReviewUtc: _now - interval),
            conceptId: 'x',
            moduleId: 'm1',
            estimatedSeconds: 20,
          );
          final SessionQueue queue = _build(
            <SessionCandidate>[_card('critical', r: 0.5), fresh],
            retention: retention,
          );
          expect(_ids(queue).first, 'fresh', reason: '$retention/$stability');
        }
      }
    });

    test('never plans three cards of a concept in a row if avoidable', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        for (int i = 0; i < 4; i++)
          _card('a$i', concept: 'A', r: 0.89 - i * 0.001),
        _card('b0', concept: 'B', r: 0.75),
      ]);
      expect(_ids(queue), <String>['a0', 'a1', 'b0', 'a2', 'a3']);
    });

    test('pulls in another concept even if it would not fit by priority', () {
      final SessionQueue queue = _build(
        <SessionCandidate>[
          for (int i = 0; i < 6; i++)
            _card('a$i', concept: 'A', r: 0.89 - i * 0.001, seconds: 40),
          _card('b0', concept: 'B', r: 0.75, seconds: 40),
        ],
        minutes: 2,
      );
      expect(_ids(queue), <String>['a0', 'a1', 'b0']);
    });

    test('keeps the concept run across learning steps and SRS cards', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        _card('step0', step: 0, concept: 'A'),
        _card('step1', step: 0, concept: 'A'),
        _card('srs_a', concept: 'A', r: 0.89),
        _card('srs_b', concept: 'B', r: 0.75),
      ]);
      expect(_ids(queue), <String>['step0', 'step1', 'srs_b', 'srs_a']);
    });

    test('still plans everything when only one concept is available', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        for (int i = 0; i < 4; i++) _card('a$i', concept: 'A'),
      ]);
      expect(queue.items, hasLength(4));
    });

    test('bundles six compatible due cards of one module', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        for (int i = 0; i < 7; i++)
          _card('m$i', memory: true, r: 0.89 - i * 0.01),
        for (int i = 0; i < 5; i++)
          _card('x$i', module: 'm2', memory: true, r: 0.895),
      ]);
      final SessionQueueItem bundle = queue.items.first;
      expect(bundle.kind, SessionItemKind.deepMatchMemory);
      expect(bundle.estimatedSeconds, 105);
      expect(
        bundle.chunkIds,
        <String>['m0', 'm1', 'm2', 'm3', 'm4', 'm5'],
      );
      expect(_ids(queue).toSet(), hasLength(_ids(queue).length));
      expect(_ids(queue), containsAll(<String>['m6', 'x0', 'x4']));
    });

    test('does not bundle five cards, mixed modules or below 105 seconds', () {
      List<SessionCandidate> cards(int count, {String? secondModule}) =>
          <SessionCandidate>[
            for (int i = 0; i < count; i++)
              _card(
                'm$i',
                memory: true,
                module: i == 0 ? secondModule ?? 'm1' : 'm1',
              ),
          ];
      bool bundled(SessionQueue q) =>
          _kinds(q).contains(SessionItemKind.deepMatchMemory);
      expect(bundled(_build(cards(5))), isFalse);
      expect(bundled(_build(cards(6, secondModule: 'm2'))), isFalse);
      expect(bundled(_build(cards(6), minutes: 2)), isTrue);
      expect(bundled(_build(cards(6), minutes: 2, warmup: true)), isFalse);
    });

    test('plans at most one leech rehab, the longest waiting one', () {
      final SessionQueue queue = _build(<SessionCandidate>[
        _card('l1',
            state: LifecycleState.leechPaused, dueAt: null, updatedAt: 9),
        _card('l2',
            state: LifecycleState.leechPaused, dueAt: null, updatedAt: 3),
      ]);
      expect(_ids(queue), <String>['l2']);
      expect(queue.totalSeconds, 65);
    });

    test('is independent of the candidate order', () {
      final List<SessionCandidate> cards = <SessionCandidate>[
        for (int i = 0; i < 20; i++)
          _card(
            'c$i',
            concept: 'k${i % 3}',
            r: 0.5 + (i % 5) * 0.1,
            seconds: 15 + i,
          ),
        _card('n1',
            state: LifecycleState.introduced, dueAt: null, sortOrder: 2),
        _card('n2',
            state: LifecycleState.introduced, dueAt: null, sortOrder: 1),
      ];
      expect(
        _ids(_build(cards.reversed.toList(), minutes: 10)),
        _ids(_build(cards, minutes: 10)),
      );
    });

    test('rejects invalid input', () {
      expect(
        () => _build(<SessionCandidate>[], minutes: 3),
        throwsArgumentError,
      );
      expect(
        () => _build(<SessionCandidate>[], retention: 0.79),
        throwsArgumentError,
      );
      expect(
        () => _build(<SessionCandidate>[_card('a'), _card('a')]),
        throwsArgumentError,
      );
      expect(
        () => _build(<SessionCandidate>[_card('a', seconds: 0)]),
        throwsArgumentError,
      );
      expect(
        () => _builder.build(
          budgetMinutes: 5,
          nowUtc: _now,
          targetRetention: 0.9,
          candidates: <SessionCandidate>[_card('a')],
          paramSetMap: const <String, FsrsParameterSet>{},
          includeWarmup: false,
        ),
        throwsStateError,
      );
    });
  });

  group('SensoryCueResolver', () {
    const SensoryCueResolver resolver = SensoryCueResolver();

    test('phrases all six channels differently for active and commute', () {
      final Set<String> prompts = <String>{
        for (final String channel in SensoryChannel.all)
          for (final String mode in <String>[
            SensoryMode.active,
            SensoryMode.commute,
          ])
            resolver.fallbackPrompt(
              channel: channel,
              sensoryMode: mode,
              term: 'el pato',
            ),
      };
      expect(prompts, hasLength(12));
      expect(prompts, everyElement(contains('el pato')));
    });

    test('selects curated prompts by mode in a fixed channel order', () {
      const List<SensoryCue> cues = <SensoryCue>[
        SensoryCue(
          channel: SensoryChannel.taste,
          activePromptMd: 'taste active',
          commutePromptMd: 'taste commute',
        ),
        SensoryCue(
          channel: SensoryChannel.movement,
          activePromptMd: 'move active',
          commutePromptMd: 'move commute',
        ),
      ];
      List<String> prompts(String mode) => resolver
          .resolve(cues: cues, sensoryMode: mode)
          .map((ResolvedSensoryCue c) => c.promptMd)
          .toList();
      expect(prompts('active'), <String>['move active', 'taste active']);
      expect(prompts('commute'), <String>['move commute', 'taste commute']);
      expect(() => prompts('silent'), throwsArgumentError);
    });
  });

  test('BrainWarmupCatalog rotates daily and plans 30 seconds', () {
    expect(BrainWarmup.estimatedSeconds, 30);
    final Set<String> week = <String>{
      for (int day = 20000; day < 20007; day++)
        BrainWarmupCatalog.forDay(day).warmupId,
    };
    expect(week, hasLength(BrainWarmupCatalog.all.length));
  });
}
