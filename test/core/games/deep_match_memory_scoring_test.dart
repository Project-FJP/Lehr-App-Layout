import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';
import 'package:lernapp/core/games/concept_sorter_engine.dart';
import 'package:lernapp/core/games/confidence_bet_evaluator.dart';
import 'package:lernapp/core/games/deep_match_memory_engine.dart';
import 'package:lernapp/core/games/game_models.dart';

const int _startUtc = 1800000000;
const List<String> _ids = <String>['a', 'b', 'c', 'd', 'e', 'f'];

/// Deterministic factory: fixed device, counted ids, one second per event.
class _FakeEventFactory implements ReviewEventFactory {
  int count = 0;

  @override
  ReviewEvent create({
    required String chunkId,
    required String phase,
    required String outcome,
    int? fsrsRating,
    int? confidenceLevel,
    int elaborationTimeMs = 0,
    String? taskId,
    String? sessionGroupId,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    final int ts = _startUtc + count;
    return ReviewEvent(
      eventId: 'event_${count++}',
      chunkId: chunkId,
      taskId: taskId,
      sessionGroupId: sessionGroupId,
      deviceId: 'device_a',
      phase: phase,
      outcome: outcome,
      fsrsRating: fsrsRating,
      confidenceLevel: confidenceLevel,
      elaborationTimeMs: elaborationTimeMs,
      paramSetId: FsrsParameterSet.defaultV1.paramSetId,
      rawTimestampUtc: ts,
      timestampUtc: ts,
      metadata: metadata,
    );
  }
}

TaskVariant _task(
  String id, {
  String gameType = GameType.clozeBuilder,
  String phase = ReviewPhase.srsRecall,
}) =>
    TaskVariant(
      taskId: '${gameType}_$id',
      gameType: gameType,
      phase: phase,
      estimatedSeconds: 20,
      payload: <String, Object?>{
        'prompt_md': 'Satz mit $id: ___',
        'expected_answer': 'canción $id',
        'distractors': <Object?>[
          <String, Object?>{'text': 'falsch $id', 'why_wrong_md': 'Ablenker'},
        ],
      },
    );

MicroChunk _chunk(
  String id, {
  List<int> levels = const <int>[1, 2, 3],
  String? backMd,
  List<TaskVariant>? tasks,
}) =>
    MicroChunk(
      chunkId: id,
      conceptId: 'concept',
      moduleId: 'module',
      title: id,
      explanationMd: 'e',
      contextMd: 'c',
      contentVersion: '1.0.0',
      contentHash: 'a' * 64,
      exampleConnections: const <ExampleConnection>[],
      sensoryCues: const [],
      strictMinimalPairs: <StrictMinimalPair>[
        StrictMinimalPair(distractor: 'paar $id', whyWrongMd: 'Minimalpaar'),
      ],
      memoryPairs: <MemoryPair>[
        for (final int level in levels)
          MemoryPair(
            level: level,
            frontMd: 'front $id $level',
            backMd: backMd ?? 'back $id $level',
            mismatchRuleMd: 'rule $id $level',
          ),
      ],
      mediaAssets: <MediaAsset>[
        MediaAsset(type: 'image', path: '$id.png', altText: id),
        MediaAsset(type: 'audio', path: '$id.mp3', altText: id),
      ],
      taskVariants: tasks ?? <TaskVariant>[_task(id)],
    );

UserProgressState _state(
  String id, {
  double stability = 10,
  String lifecycleState = LifecycleState.inSrs,
}) =>
    UserProgressState.initial(
      chunkId: id,
      paramSetId: FsrsParameterSet.defaultV1.paramSetId,
      updatedAtUtc: _startUtc - 1000,
      lifecycleState: lifecycleState,
    ).copyWith(
      learningStepIndex: 1,
      fsrsStability: stability,
      fsrsDifficulty: 5.0,
      lastReviewUtc: _startUtc - 86400 * 10,
    );

List<MemoryEntry> _entries({
  Map<String, double> stabilities = const <String, double>{},
}) =>
    <MemoryEntry>[
      for (final String id in _ids)
        MemoryEntry(
          chunk: _chunk(id),
          state: _state(id, stability: stabilities[id] ?? 10),
        ),
    ];

DeepMatchMemoryEngine _engine({
  List<MemoryEntry>? entries,
  int level = 1,
  int seed = 1,
  ReviewEventFactory? factory,
}) =>
    DeepMatchMemoryEngine(
      entries: entries ?? _entries(),
      level: level,
      sessionGroupId: 'group_1',
      eventFactory: factory ?? _FakeEventFactory(),
      random: math.Random(seed),
    );

int _at(DeepMatchMemoryEngine engine, String id, MemorySide side) =>
    engine.cards.indexWhere(
      (MemoryCard card) => card.chunkId == id && card.side == side,
    );

/// Taps the front of [front] and the back of [back].
MemoryTurn _tap(DeepMatchMemoryEngine engine, String front, String back) {
  engine.selectCard(_at(engine, front, MemorySide.front));
  return engine.selectCard(_at(engine, back, MemorySide.back));
}

void _solve(DeepMatchMemoryEngine engine) {
  for (final String id in _ids) {
    _tap(engine, id, id);
  }
}

MemoryResult _submit(
  DeepMatchMemoryEngine engine,
  String answer, {
  int elapsedMs = 3000,
  int? confidence,
}) =>
    engine.submitTransfer(
      answer: answer,
      elapsedMs: elapsedMs,
      boardElapsedMs: 60005,
      confidence: confidence,
    );

Map<String, int?> _ratings(MemoryResult result) => <String, int?>{
      for (final ReviewEvent e in result.events) e.chunkId: e.fsrsRating,
    };

ReviewEvent _eventOf(MemoryResult result, String id) =>
    result.events.singleWhere((ReviewEvent e) => e.chunkId == id);

void main() {
  group('UT-03 memory board', () {
    test('shows 12 open cards of 6 chunks on every level', () {
      for (final int level in <int>[1, 2, 3]) {
        final DeepMatchMemoryEngine engine = _engine(level: level);

        expect(engine.cards, hasLength(12));
        expect(
          engine.cards.map((MemoryCard c) => c.textMd),
          unorderedEquals(<String>[
            for (final String id in _ids) ...<String>[
              'front $id $level',
              'back $id $level',
            ],
          ]),
        );
      }
    });

    test('only the front of level 1 offers the audio of its chunk', () {
      for (final MemoryCard card in _engine().cards) {
        expect(
          card.audio?.path,
          card.side == MemorySide.front ? '${card.chunkId}.mp3' : null,
        );
      }
      expect(
        _engine(level: 2).cards.every((MemoryCard c) => c.audio == null),
        isTrue,
      );
    });

    test('the random source alone decides the order', () {
      List<String> order(int seed) => <String>[
            for (final MemoryCard c in _engine(seed: seed).cards) c.textMd,
          ];

      expect(order(1), order(1));
      expect(order(1), isNot(order(2)));
    });

    test('rejects boards that are no fair set of 6 chunks', () {
      List<MemoryEntry> withLast(MicroChunk chunk, [UserProgressState? state]) =>
          <MemoryEntry>[
            ..._entries().take(5),
            MemoryEntry(chunk: chunk, state: state ?? _state(chunk.chunkId)),
          ];
      final Map<String, List<MemoryEntry>> broken = <String, List<MemoryEntry>>{
        'five chunks': _entries().take(5).toList(),
        'same chunk twice': withLast(_chunk('a', backMd: 'other')),
        'a seventh entry': <MemoryEntry>[..._entries(), _entries().first],
        'no pair of this level': withLast(_chunk('f', levels: <int>[2])),
        'two equal backs': withLast(_chunk('f', backMd: ' BACK  a 1')),
        'foreign state': withLast(_chunk('f'), _state('x')),
        'no free recall task': withLast(
          _chunk('f', tasks: <TaskVariant>[
            _task('f', phase: ReviewPhase.comprehension),
            _task('f', gameType: GameType.miniFeynman),
          ]),
        ),
        for (final String lifecycle in <String>[
          LifecycleState.locked,
          LifecycleState.introduced,
          LifecycleState.leechPaused,
          LifecycleState.archived,
        ])
          lifecycle:
              withLast(_chunk('f'), _state('f', lifecycleState: lifecycle)),
      };

      broken.forEach((String reason, List<MemoryEntry> entries) {
        expect(
          () => _engine(entries: entries),
          throwsArgumentError,
          reason: reason,
        );
      });
    });

    test('accepts MASTERED cards', () {
      final List<MemoryEntry> entries = <MemoryEntry>[
        ..._entries().take(5),
        MemoryEntry(
          chunk: _chunk('f'),
          state: _state('f', lifecycleState: LifecycleState.mastered),
        ),
      ];

      expect(_engine(entries: entries).cards, hasLength(12));
    });
  });

  group('UT-03 memory turns', () {
    test('a mismatch counts for the two chosen chunks only', () {
      final DeepMatchMemoryEngine engine = _engine();

      final MemoryTurn turn = _tap(engine, 'a', 'b');

      expect(turn.move, MemoryMove.mismatch);
      expect(turn.mismatchRuleMd, 'rule a 1');
      expect(engine.pairMistakes, <String, int>{
        'a': 1,
        'b': 1,
        'c': 0,
        'd': 0,
        'e': 0,
        'f': 0,
      });
      expect(engine.selectedIndex, isNull);
      expect(engine.matchedChunkIds, isEmpty);
    });

    test('explains the front card, whichever card was tapped first', () {
      final DeepMatchMemoryEngine engine = _engine();

      engine.selectCard(_at(engine, 'b', MemorySide.back));
      final MemoryTurn turn =
          engine.selectCard(_at(engine, 'a', MemorySide.front));

      expect(turn.mismatchRuleMd, 'rule a 1');
    });

    test('a match is final and costs nothing', () {
      final DeepMatchMemoryEngine engine = _engine();

      final MemoryTurn turn = _tap(engine, 'a', 'a');

      expect(turn.move, MemoryMove.match);
      expect(turn.mismatchRuleMd, isNull);
      expect(engine.matchedChunkIds, <String>{'a'});
      expect(engine.pairMistakes.values.every((int n) => n == 0), isTrue);
      expect(
        () => engine.selectCard(_at(engine, 'a', MemorySide.back)),
        throwsStateError,
      );
    });

    test('tapping the same side moves the choice, the same card clears it', () {
      final DeepMatchMemoryEngine engine = _engine();
      final int a = _at(engine, 'a', MemorySide.front);
      final int b = _at(engine, 'b', MemorySide.front);

      expect(engine.selectCard(a).move, MemoryMove.selected);
      expect(engine.selectCard(b).move, MemoryMove.selected);
      expect(engine.selectedIndex, b);
      expect(engine.selectCard(b).move, MemoryMove.cleared);
      expect(engine.selectedIndex, isNull);
      expect(engine.pairMistakes.values.every((int n) => n == 0), isTrue);
    });
  });

  group('UT-03 transfer question', () {
    test('opens after the sixth pair and not before', () {
      final DeepMatchMemoryEngine engine = _engine();
      for (final String id in _ids.take(5)) {
        _tap(engine, id, id);
      }

      expect(engine.transfer, isNull);
      expect(() => _submit(engine, 'canción a'), throwsStateError);

      _tap(engine, 'f', 'f');
      expect(engine.transfer, isNotNull);
    });

    test('asks the chunk with the most mistakes', () {
      final DeepMatchMemoryEngine engine = _engine(
        entries: _entries(stabilities: <String, double>{'a': 1}),
      );
      _tap(engine, 'd', 'e');
      _tap(engine, 'd', 'f');
      _solve(engine);

      expect(engine.transfer!.chunkId, 'd');
      expect(engine.transfer!.taskId, 'cloze_builder_d');
      expect(engine.transfer!.payload.promptMd, 'Satz mit d: ___');
    });

    test('a tie goes to the lowest stability, then to the smallest id', () {
      final DeepMatchMemoryEngine byStability = _engine(
        entries: _entries(stabilities: <String, double>{'e': 2, 'f': 1}),
      );
      _tap(byStability, 'd', 'e');
      _solve(byStability);
      expect(byStability.transfer!.chunkId, 'e');

      final DeepMatchMemoryEngine byId =
          _engine(entries: _entries().reversed.toList());
      _tap(byId, 'e', 'd');
      _solve(byId);
      expect(byId.transfer!.chunkId, 'd');
    });

    test('prefers a cloze task and falls back to reverse recall', () {
      String taskFor(List<TaskVariant> tasks) {
        final DeepMatchMemoryEngine engine = _engine(entries: <MemoryEntry>[
          MemoryEntry(chunk: _chunk('a', tasks: tasks), state: _state('a')),
          ..._entries().skip(1),
        ]);
        _solve(engine);
        return engine.transfer!.taskId;
      }

      final TaskVariant reverse = _task('a', gameType: GameType.reverseRecall);
      expect(taskFor(<TaskVariant>[reverse]), 'reverse_recall_a');
      expect(taskFor(<TaskVariant>[reverse, _task('a')]), 'cloze_builder_a');
    });

    test('uses minimal pairs of the chunk and distractors of the task', () {
      String? feedback(String answer) {
        final DeepMatchMemoryEngine engine = _engine();
        _solve(engine);
        return _submit(engine, answer).evaluation.feedbackMd;
      }

      expect(feedback('paar a'), 'Minimalpaar');
      expect(feedback('falsch a'), 'Ablenker');
    });
  });

  group('UT-03 scoring per chunk', () {
    test('rates each chunk by its own mistakes', () {
      final DeepMatchMemoryEngine engine = _engine();
      _tap(engine, 'a', 'b');
      _tap(engine, 'a', 'c');
      _solve(engine);

      final MemoryResult result = _submit(engine, 'canción a');

      expect(_ratings(result), <String, int>{
        'a': 1,
        'b': 2,
        'c': 2,
        'd': 3,
        'e': 3,
        'f': 3,
      });
      for (final ReviewEvent e in result.events) {
        expect(e.outcome, e.fsrsRating == 1 ? 'failed' : 'passed');
      }
    });

    test('a missed transfer question hurts only its own chunk', () {
      final DeepMatchMemoryEngine engine = _engine();
      _solve(engine);

      final MemoryResult result = _submit(engine, 'keine Ahnung');

      expect(_ratings(result), <String, int>{
        'a': 1,
        for (final String id in _ids.skip(1)) id: 3,
      });
    });

    test('an accent slip is no miss, so the pair mistakes decide', () {
      final DeepMatchMemoryEngine clean = _engine();
      _solve(clean);
      expect(_ratings(_submit(clean, 'cancion a', confidence: 3))['a'], 3);

      final DeepMatchMemoryEngine oneMistake = _engine();
      _tap(oneMistake, 'a', 'b');
      _solve(oneMistake);
      expect(_ratings(_submit(oneMistake, 'cancion a'))['a'], 2);
    });

    test('Easy needs no mistake, an exact fast answer and confidence 3', () {
      int? rating({
        int elapsedMs = 4000,
        int? confidence = 3,
        bool mistake = false,
      }) {
        final DeepMatchMemoryEngine engine = _engine();
        if (mistake) _tap(engine, 'a', 'b');
        _solve(engine);
        final MemoryResult result = _submit(
          engine,
          'canción a',
          elapsedMs: elapsedMs,
          confidence: confidence,
        );
        for (final String id in _ids.skip(2)) {
          expect(_eventOf(result, id).fsrsRating, 3);
        }
        return _eventOf(result, 'a').fsrsRating;
      }

      expect(rating(), 4);
      expect(rating(elapsedMs: 4001), 3);
      expect(rating(confidence: 2), 3);
      expect(rating(confidence: null), 3);
      expect(rating(mistake: true), 2);
    });

    test('writes 6 events of one group, one second apart', () {
      final DeepMatchMemoryEngine engine = _engine();
      _solve(engine);

      final List<ReviewEvent> events = _submit(engine, 'canción a').events;

      expect(events.map((ReviewEvent e) => e.chunkId), _ids);
      expect(
        events.map((ReviewEvent e) => e.sessionGroupId).toSet(),
        <String>{'group_1'},
      );
      expect(
        events.map((ReviewEvent e) => e.phase).toSet(),
        <String>{ReviewPhase.srsRecall},
      );
      expect(
        events.map((ReviewEvent e) => e.timestampUtc),
        <int>[for (int i = 0; i < 6; i++) _startUtc + i],
      );
    });

    test('only the transfer event is a free recall with task and confidence',
        () {
      final DeepMatchMemoryEngine engine = _engine();
      _tap(engine, 'c', 'd');
      _solve(engine);

      final MemoryResult result = _submit(engine, 'canción c', confidence: 2);

      for (final ReviewEvent e in result.events) {
        final bool isTransfer = e.chunkId == 'c';
        expect(
          e.metadata,
          isTransfer
              ? isEmpty
              : <String, Object?>{'recall_mode': 'matching'},
        );
        expect(e.taskId, isTransfer ? 'cloze_builder_c' : isNull);
        expect(e.confidenceLevel, isTransfer ? 2 : isNull);
      }
    });

    test('splits the board time without losing a millisecond', () {
      final DeepMatchMemoryEngine engine = _engine();
      _solve(engine);

      final MemoryResult result = _submit(engine, 'canción a', elapsedMs: 3000);

      expect(_eventOf(result, 'b').elaborationTimeMs, 10000);
      expect(_eventOf(result, 'a').elaborationTimeMs, 13005);
    });

    test('a second submit creates no more events', () {
      final _FakeEventFactory factory = _FakeEventFactory();
      final DeepMatchMemoryEngine engine = _engine(factory: factory);
      _solve(engine);
      _submit(engine, 'canción a');

      expect(() => _submit(engine, 'canción a'), throwsStateError);
      expect(factory.count, 6);
    });

    test('through the applier only the transfer chunk becomes MASTERED', () {
      final List<MemoryEntry> entries = <MemoryEntry>[
        for (final String id in _ids)
          MemoryEntry(
            chunk: _chunk(id),
            state: _state(id, stability: 30).copyWith(reps: 5),
          ),
      ];
      final DeepMatchMemoryEngine engine = _engine(entries: entries);
      _solve(engine);
      final MemoryResult result = _submit(engine, 'canción a');

      for (final MemoryEntry entry in entries) {
        final UserProgressState after =
            const ReviewEventApplier().applyReviewEvent(
          state: entry.state,
          event: _eventOf(result, entry.chunk.chunkId),
          paramSet: FsrsParameterSet.defaultV1,
          targetRetention: 0.9,
        );
        expect(after.reps, 6);
        expect(
          after.lifecycleState,
          entry.chunk.chunkId == 'a'
              ? LifecycleState.mastered
              : LifecycleState.inSrs,
        );
      }
    });
  });

  group('UT-03 concept sorter', () {
    Map<String, Object?> payload({
      List<Object?> categories = const <Object?>['por', 'para'],
      List<(String, String)> items = const <(String, String)>[
        ('a', 'por'),
        ('a', 'por'),
        ('b', 'por'),
        ('c', 'para'),
        ('c', 'para'),
      ],
    }) =>
        <String, Object?>{
          'categories': categories,
          'items': <Object?>[
            for (final (int i, (String, String) item) in items.indexed)
              <String, Object?>{
                'chunk_id': item.$1,
                'text_md': 'text $i',
                'correct_category': item.$2,
                'why_wrong_md': 'why $i',
              },
          ],
        };

    ConceptSorterEngine sorter({
      Map<String, Object?>? data,
      String gameType = GameType.conceptSorter,
      int seed = 1,
    }) =>
        ConceptSorterEngine(
          task: TaskVariant(
            taskId: 'sorter_1',
            gameType: gameType,
            phase: ReviewPhase.srsRecall,
            estimatedSeconds: 40,
            payload: data ?? payload(),
          ),
          sessionGroupId: 'group_2',
          eventFactory: _FakeEventFactory(),
          random: math.Random(seed),
        );

    String otherThan(String category) => category == 'por' ? 'para' : 'por';

    void assign(ConceptSorterEngine engine, int index, {int mistakes = 0}) {
      final String correct = engine.items[index].correctCategory;
      for (int i = 0; i < mistakes; i++) {
        engine.selectItem(index);
        engine.assignCategory(otherThan(correct));
      }
      engine.selectItem(index);
      expect(engine.assignCategory(correct).isCorrect, isTrue);
    }

    test('mixes the categories without a pattern that gives them away', () {
      final Set<String> orders = <String>{};
      for (int seed = 0; seed < 50; seed++) {
        final List<SorterItem> items = sorter(seed: seed).items;
        final List<String> order = <String>[
          for (final SorterItem i in items) i.correctCategory,
        ];
        orders.add(order.join(' '));

        expect(
          items.map((SorterItem i) => i.textMd),
          unorderedEquals(<String>[for (int i = 0; i < 5; i++) 'text $i']),
        );
        for (int i = 2; i < order.length; i++) {
          expect(
            order.sublist(i - 2, i + 1).toSet(),
            hasLength(2),
            reason: 'three in a row with seed $seed',
          );
        }
      }
      // Strict alternation would reveal every next answer.
      expect(orders, contains('por para por para por'));
      expect(orders.length, greaterThan(3));
    });

    test('accepts items that cannot be mixed well', () {
      final ConceptSorterEngine engine = sorter(
        data: payload(items: <(String, String)>[
          for (int i = 0; i < 6; i++) ('a', i == 0 ? 'para' : 'por'),
        ]),
      );

      // Three in a row is the best order for 5 to 1.
      final int para = engine.items
          .indexWhere((SorterItem i) => i.correctCategory == 'para');
      expect(para, anyOf(2, 3));
    });

    test('a wrong category explains at once and keeps the item open', () {
      final ConceptSorterEngine engine = sorter();
      final SorterItem item = engine.items.first;

      engine.selectItem(0);
      final SorterTurn turn =
          engine.assignCategory(otherThan(item.correctCategory));

      expect(turn.isCorrect, isFalse);
      expect(turn.whyWrongMd, item.whyWrongMd);
      expect(engine.solvedIndexes, isEmpty);
      expect(engine.selectedIndex, 0);
      expect(
        engine.assignCategory(item.correctCategory).whyWrongMd,
        isNull,
      );
      expect(engine.solvedIndexes, <int>{0});
      expect(engine.selectedIndex, isNull);
    });

    test('guards the order item, category, finish', () {
      final ConceptSorterEngine engine = sorter();

      expect(() => engine.assignCategory('por'), throwsStateError);
      expect(() => engine.finish(elapsedMs: 1), throwsStateError);
      assign(engine, 0);
      expect(() => engine.selectItem(0), throwsStateError);
      engine.selectItem(1);
      expect(() => engine.assignCategory('unknown'), throwsArgumentError);
    });

    test('adds up the mistakes of all items of a chunk', () {
      final ConceptSorterEngine engine = sorter();
      for (int i = 0; i < engine.items.length; i++) {
        final String id = engine.items[i].chunkId;
        // One mistake on each of the two items of a, one on b, none on c.
        assign(engine, i, mistakes: id == 'c' ? 0 : 1);
      }

      final List<ReviewEvent> events = engine.finish(elapsedMs: 30001);

      expect(<String, int?>{
        for (final ReviewEvent e in events) e.chunkId: e.fsrsRating,
      }, <String, int>{'a': 1, 'b': 2, 'c': 3});
      expect(events, hasLength(3));
      for (final ReviewEvent e in events) {
        expect(e.outcome, e.fsrsRating == 1 ? 'failed' : 'passed');
        expect(e.phase, ReviewPhase.srsRecall);
        expect(e.taskId, 'sorter_1');
        expect(e.sessionGroupId, 'group_2');
        expect(e.metadata, isEmpty);
      }
      expect(
        events.fold<int>(0, (int sum, ReviewEvent e) => sum + e.elaborationTimeMs),
        30001,
      );
      expect(() => engine.finish(elapsedMs: 1), throwsStateError);
    });

    test('rejects payloads outside the limits', () {
      final Map<String, Map<String, Object?>> broken =
          <String, Map<String, Object?>>{
        'one category': payload(categories: <Object?>['por']),
        'four categories':
            payload(categories: <Object?>['por', 'para', 'x', 'y']),
        'same category twice':
            payload(categories: <Object?>['por', 'para', 'para']),
        'three items': payload(items: <(String, String)>[
          ('a', 'por'),
          ('b', 'para'),
          ('c', 'por'),
        ]),
        'seven items': payload(items: <(String, String)>[
          for (int i = 0; i < 7; i++) ('a', i.isEven ? 'por' : 'para'),
        ]),
        'unknown category': payload(items: <(String, String)>[
          ('a', 'por'),
          ('b', 'para'),
          ('c', 'por'),
          ('d', 'sin'),
        ]),
      };

      broken.forEach((String reason, Map<String, Object?> data) {
        expect(
          () => sorter(data: data),
          throwsArgumentError,
          reason: reason,
        );
      });
      expect(
        () => sorter(gameType: GameType.clozeBuilder),
        throwsArgumentError,
      );
    });
  });

  group('UT-03 confidence bet', () {
    const ConfidenceBetEvaluator evaluator = ConfidenceBetEvaluator();

    ReviewEvent bet(
      int index,
      int? confidence,
      int? rating, {
      String phase = ReviewPhase.srsRecall,
      String? outcome,
    }) =>
        ReviewEvent(
          eventId: 'bet_$index',
          chunkId: 'a',
          deviceId: 'device_a',
          phase: phase,
          outcome: outcome ??
              (rating == 1 ? ReviewOutcome.failed : ReviewOutcome.passed),
          fsrsRating: rating,
          confidenceLevel: confidence,
          paramSetId: FsrsParameterSet.defaultV1.paramSetId,
          rawTimestampUtc: _startUtc + index,
          timestampUtc: _startUtc + index,
        );

    List<ReviewEvent> bets(List<(int, int)> values) => <ReviewEvent>[
          for (final (int i, (int, int) v) in values.indexed)
            bet(i, v.$1, v.$2),
        ];

    test('maps the three levels and rejects others', () {
      expect(ConfidenceBetEvaluator.expectedAccuracy(1), 0.33);
      expect(ConfidenceBetEvaluator.expectedAccuracy(2), 0.66);
      expect(ConfidenceBetEvaluator.expectedAccuracy(3), 0.95);
      expect(
        () => ConfidenceBetEvaluator.expectedAccuracy(0),
        throwsArgumentError,
      );
      expect(
        () => ConfidenceBetEvaluator.expectedAccuracy(4),
        throwsArgumentError,
      );
    });

    test('blocks Easy below confidence 3 and leaves other ratings alone', () {
      int cap(int rating, int? confidence) => ConfidenceBetEvaluator.capRating(
            rating: rating,
            confidence: confidence,
          );

      expect(cap(4, 3), 4);
      for (final int? confidence in <int?>[1, 2, null]) {
        expect(cap(4, confidence), 3);
        for (final int rating in <int>[1, 2, 3]) {
          expect(cap(rating, confidence), rating);
        }
      }
    });

    test('delta is expected minus actual accuracy, Hard counts as a hit', () {
      final CalibrationResult result = evaluator.evaluate(
        bets(<(int, int)>[(3, 2), (3, 1), (2, 3), (2, 1), (1, 4)]),
      );

      // (0.95 + 0.95 + 0.66 + 0.66 + 0.33) / 5 - 3 / 5
      expect(result.delta, closeTo(0.11, 1e-9));
      expect(result.sampleSize, 5);
      expect(result.shouldTriggerCalibrationCheck, isFalse);
    });

    test('exactly +0.12 does not trigger a check, more does', () {
      // (0.95 + 0.66 + 3 * 0.33) / 5 - 2 / 5 == 0.12
      final CalibrationResult limit = evaluator.evaluate(
        bets(<(int, int)>[(3, 3), (2, 3), (1, 1), (1, 1), (1, 1)]),
      );
      expect(limit.delta, closeTo(0.12, 1e-9));
      expect(limit.shouldTriggerCalibrationCheck, isFalse);

      final CalibrationResult over = evaluator.evaluate(
        bets(<(int, int)>[(3, 3), (2, 3), (2, 1), (1, 1), (1, 1)]),
      );
      expect(over.delta, closeTo(0.186, 1e-9));
      expect(over.shouldTriggerCalibrationCheck, isTrue);
    });

    test('needs 5 events and never triggers on underconfidence', () {
      expect(
        evaluator
            .evaluate(bets(List<(int, int)>.filled(4, (3, 1))))
            .shouldTriggerCalibrationCheck,
        isFalse,
      );
      expect(
        evaluator
            .evaluate(bets(List<(int, int)>.filled(5, (3, 1))))
            .shouldTriggerCalibrationCheck,
        isTrue,
      );
      final CalibrationResult under =
          evaluator.evaluate(bets(List<(int, int)>.filled(5, (1, 3))));
      expect(under.delta, closeTo(-0.67, 1e-9));
      expect(under.shouldTriggerCalibrationCheck, isFalse);
    });

    test('ignores skipped events and events without confidence', () {
      final CalibrationResult result = evaluator.evaluate(<ReviewEvent>[
        bet(0, 3, 3),
        bet(1, null, 1),
        bet(2, 3, null, outcome: ReviewOutcome.skipped),
      ]);

      expect(result.sampleSize, 1);
      expect(result.delta, closeTo(-0.05, 1e-9));
      final CalibrationResult empty = evaluator.evaluate(<ReviewEvent>[]);
      expect(empty.sampleSize, 0);
      expect(empty.delta, 0);
    });

    test('an event without rating counts by its outcome', () {
      final CalibrationResult result = evaluator.evaluate(<ReviewEvent>[
        bet(0, 3, null, phase: ReviewPhase.calibration),
        bet(
          1,
          3,
          null,
          phase: ReviewPhase.calibration,
          outcome: ReviewOutcome.failed,
        ),
      ]);

      expect(result.delta, closeTo(0.45, 1e-9));
    });

    test('uses only the latest events, in any input order', () {
      final List<ReviewEvent> events = bets(<(int, int)>[
        ...List<(int, int)>.filled(5, (3, 1)),
        ...List<(int, int)>.filled(5, (3, 3)),
      ]);
      const ConfidenceBetEvaluator lastFive =
          ConfidenceBetEvaluator(windowSize: 5);

      expect(lastFive.evaluate(events).delta, closeTo(-0.05, 1e-9));
      expect(lastFive.evaluate(events.reversed).delta, closeTo(-0.05, 1e-9));
      expect(evaluator.evaluate(events).delta, closeTo(0.45, 1e-9));
    });
  });
}
