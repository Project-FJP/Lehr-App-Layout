import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';
import 'package:lernapp/core/games/cloze_builder_engine.dart';
import 'package:lernapp/core/games/connection_smith_engine.dart';
import 'package:lernapp/core/games/game_models.dart';
import 'package:lernapp/core/games/text_answer_evaluator.dart';
import 'package:lernapp/core/session/sensory_cue_resolver.dart';

const int _startUtc = 1800000000;

/// Deterministic factory: fixed device, counted ids, one second per event.
class _FakeEventFactory implements ReviewEventFactory {
  int _count = 0;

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
    final int ts = _startUtc + _count;
    return ReviewEvent(
      eventId: 'event_${_count++}',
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

Map<String, Object?> _chunkMap() => <String, Object?>{
      'chunk_id': 'el_pato',
      'concept_id': 'animals',
      'module_id': 'a1',
      'title': 'el pato',
      'explanation_md': 'El pato heißt die Ente.',
      'context_md': 'Veo el pato.',
      'content_version': '1.0.0',
      'content_hash': 'a' * 64,
      'status': 'active',
      'prerequisites': <Object?>['articles'],
      'tags': <Object?>['animals'],
      'example_connections': <Object?>[
        <String, Object?>{'keyword': 'Pate', 'bridge_md': 'Der Pate füttert.'},
        <String, Object?>{'keyword': 'Patte', 'bridge_md': 'Nasse Patte.'},
      ],
      'sensory_cues': <Object?>[
        <String, Object?>{
          'channel': 'sound',
          'active_prompt_md': 'Quake laut.',
          'commute_prompt_md': 'Höre das Quaken innerlich.',
        },
      ],
      'strict_minimal_pairs': <Object?>[
        <String, Object?>{
          'distractor': 'la pata',
          'why_wrong_md': 'La pata ist die Pfote.',
        },
      ],
      'memory_pairs': <Object?>[
        <String, Object?>{
          'level': 1,
          'front_md': 'el pato',
          'back_md': 'die Ente',
          'mismatch_rule_md': 'Pato ist ein Tier.',
        },
      ],
      'media_assets': <Object?>[
        <String, Object?>{
          'type': 'image',
          'path': 'assets/images/pato.png',
          'alt_text': 'Eine Ente',
        },
      ],
      'task_variants': <Object?>[
        <String, Object?>{
          'task_id': 'smith_1',
          'game_type': 'connection_smith',
          'phase': 'comprehension',
          'estimated_seconds': 85,
          'payload': <String, Object?>{'prompt_md': 'Bau eine Brücke.'},
        },
        <String, Object?>{
          'task_id': 'cloze_1',
          'game_type': 'cloze_builder',
          'phase': 'srs_recall',
          'estimated_seconds': 20,
          'payload': <String, Object?>{
            'prompt_md': 'Veo ___.',
            'expected_answer': 'el pato',
            'word_bank': <Object?>['el pato', 'la pata', 'el plato'],
            'distractors': <Object?>[
              <String, Object?>{
                'text': 'el plato',
                'why_wrong_md': 'El plato ist der Teller.',
              },
            ],
            'hints': <Object?>['Ein Wasservogel'],
          },
        },
      ],
    };

final MicroChunk _chunk = MicroChunk.fromMap(_chunkMap());
final TaskVariant _smithTask = _chunk.taskVariants.first;
final TaskVariant _clozeTask = _chunk.taskVariants.last;

const TextAnswerEvaluator _evaluator = TextAnswerEvaluator();

void _expectEvaluation(
  TextAnswerEvaluation actual,
  AnswerMatch match,
  int rating, [
  Object? feedback,
]) {
  expect(actual.match, match);
  expect(actual.rating, rating);
  if (feedback != null) expect(actual.feedbackMd, feedback);
}

TextAnswerEvaluation _check(
  String answer,
  String expected, [
  Map<String, String> wrong = const <String, String>{},
]) {
  return _evaluator.evaluate(
    userAnswer: answer,
    expectedAnswer: expected,
    wrongAnswers: <StrictMinimalPair>[
      for (final MapEntry<String, String> e in wrong.entries)
        StrictMinimalPair(distractor: e.key, whyWrongMd: e.value),
    ],
  );
}

UserProgressState _state(String lifecycleState, {int learningStepIndex = 0}) =>
    UserProgressState.initial(
      chunkId: 'el_pato',
      paramSetId: FsrsParameterSet.defaultV1.paramSetId,
      updatedAtUtc: _startUtc - 1000,
      lifecycleState: lifecycleState,
    ).copyWith(learningStepIndex: learningStepIndex);

UserProgressState _apply(UserProgressState state, ReviewEvent event) =>
    const ReviewEventApplier().applyReviewEvent(
      state: state,
      event: event,
      paramSet: FsrsParameterSet.defaultV1,
      targetRetention: 0.9,
    );

void main() {
  group('game models', () {
    test('a full chunk survives fromMap and toMap through JSON', () {
      final Object? decoded = jsonDecode(jsonEncode(_chunkMap()));
      final MicroChunk chunk =
          MicroChunk.fromMap(decoded! as Map<String, Object?>);

      expect(chunk.toMap(), _chunkMap());
      expect(chunk.sensoryCues.single.channel, SensoryChannel.sound);
      expect(chunk.memoryPairs.single.level, 1);
      expect(chunk.mediaAssets.single.altText, 'Eine Ente');
    });

    test('tags are optional and never written as an empty list', () {
      final Map<String, Object?> map = _chunkMap()..remove('tags');

      expect(MicroChunk.fromMap(map).toMap(), map);
    });

    test('the cloze payload accepts missing optional keys', () {
      final ClozePayload payload = ClozePayload.fromMap(<String, Object?>{
        'prompt_md': 'p',
        'expected_answer': 'a',
      });

      expect(payload.wordBank, isEmpty);
      expect(payload.distractors, isEmpty);
      expect(payload.hints, isEmpty);
    });
  });

  group('IT-02 TextAnswerEvaluator', () {
    test('el plato and la pata fail against el pato with their own reason', () {
      const Map<String, String> wrong = <String, String>{
        'la pata': 'Pfote',
        'el plato': 'Teller',
      };

      _expectEvaluation(
        _check('el plato', 'el pato', wrong),
        AnswerMatch.minimalPair,
        1,
        'Teller',
      );
      _expectEvaluation(
        _check(' La  PATA ', 'el pato', wrong),
        AnswerMatch.minimalPair,
        1,
        'Pfote',
      );
    });

    test('el plato and la pata fail even when the content lists no pair', () {
      _expectEvaluation(_check('el plato', 'el pato'), AnswerMatch.wrong, 1);
      _expectEvaluation(_check('la pata', 'el pato'), AnswerMatch.wrong, 1);
    });

    test('accent and ñ minimal pairs beat the accent rule', () {
      _expectEvaluation(
        _check('el', 'él', <String, String>{'el': 'Artikel'}),
        AnswerMatch.minimalPair,
        1,
        'Artikel',
      );
      _expectEvaluation(
        _check('ano', 'año', <String, String>{'ano': 'After'}),
        AnswerMatch.minimalPair,
        1,
        'After',
      );
    });

    test('a minimal pair with a stray accent is still the wrong word', () {
      _expectEvaluation(
        _check('anó', 'año', <String, String>{'ano': 'After'}),
        AnswerMatch.minimalPair,
        1,
        'After',
      );
      _expectEvaluation(
        _check('hermaná', 'hermano', <String, String>{'hermana': 'Schwester'}),
        AnswerMatch.minimalPair,
        1,
        'Schwester',
      );
    });

    test('the literal entry explains, even behind one that differs by accent',
        () {
      _expectEvaluation(
        _check('papa', 'mapa', <String, String>{
          'papá': 'Vater',
          'papa': 'Kartoffel',
        }),
        AnswerMatch.minimalPair,
        1,
        'Kartoffel',
      );
    });

    test('an accent slip in another word is not blamed on the pair', () {
      _expectEvaluation(
        _check('él año', 'el año', <String, String>{'el ano': 'After'}),
        AnswerMatch.diacritics,
        2,
      );
    });

    test('a minimal pair beats the typo rule', () {
      _expectEvaluation(
        _check('hermana', 'hermano', <String, String>{'hermana': 'Schwester'}),
        AnswerMatch.minimalPair,
        1,
        'Schwester',
      );
    });

    test('the exact answer wins over a pair listed by mistake', () {
      _expectEvaluation(
        _check('el pato', 'el pato', <String, String>{'el pato': 'x'}),
        AnswerMatch.exact,
        3,
      );
    });

    test('ignores case and whitespace for an exact match', () {
      final TextAnswerEvaluation result = _check('  EL \t pato\n', 'el pato');

      _expectEvaluation(result, AnswerMatch.exact, 3);
      expect(result.feedbackMd, isNull);
      expect(result.isMissed, isFalse);
    });

    test('a pure accent difference is hard and shows the spelling', () {
      _expectEvaluation(
        _check('cancion', 'canción'),
        AnswerMatch.diacritics,
        2,
        contains('canción'),
      );
      _expectEvaluation(
        _check('manana', 'mañana'),
        AnswerMatch.diacritics,
        2,
        contains('Akzente'),
      );
    });

    test('treats composed and combining accents alike', () {
      _expectEvaluation(
        _check('cancio\u0301n', 'canción'),
        AnswerMatch.exact,
        3,
      );
      _expectEvaluation(
        _check('AN\u0303O', 'año', <String, String>{'ano': 'After'}),
        AnswerMatch.exact,
        3,
      );
      _expectEvaluation(
        _check('canción', 'cancio\u0301n'),
        AnswerMatch.exact,
        3,
      );
      _expectEvaluation(
        _check('él', 'el', <String, String>{'e\u0301l': 'Pronomen'}),
        AnswerMatch.minimalPair,
        1,
        'Pronomen',
      );
    });

    test('one typo is hard from five letters of the differing word on', () {
      for (final String typo in <String>['gatto', 'gaito', 'gatoo']) {
        _expectEvaluation(_check(typo, 'gato'), AnswerMatch.wrong, 1);
      }
      for (final String typo in <String>['pero', 'perrro', 'pelro', 'xperro']) {
        _expectEvaluation(
          _check(typo, 'perro'),
          AnswerMatch.typo,
          2,
          contains('Tippfehler'),
        );
      }
      _expectEvaluation(_check('porra', 'perro'), AnswerMatch.wrong, 1);
      _expectEvaluation(_check('per', 'perro'), AnswerMatch.wrong, 1);
    });

    test('measures the word, not the whole answer', () {
      _expectEvaluation(_check('el gato', 'el pato'), AnswerMatch.wrong, 1);
      _expectEvaluation(
        _check('el hermamo', 'el hermano'),
        AnswerMatch.typo,
        2,
      );
      _expectEvaluation(
        _check('la hermano', 'el hermano'),
        AnswerMatch.wrong,
        1,
      );
      _expectEvaluation(
        _check('mi hermamo grnde', 'mi hermano grande'),
        AnswerMatch.wrong,
        1,
      );
      _expectEvaluation(_check('hermano', 'el hermano'), AnswerMatch.wrong, 1);
    });

    test('an empty answer is missed', () {
      final TextAnswerEvaluation result = _check('   ', 'el pato');

      _expectEvaluation(result, AnswerMatch.wrong, 1, contains('Keine'));
      expect(result.isMissed, isTrue);
    });

    test('easy needs full confidence, speed and no hints', () {
      int rate({int? confidence = 3, int? ms = 4000, int hints = 0}) =>
          _evaluator
              .evaluate(
                userAnswer: 'sí',
                expectedAnswer: 'sí',
                confidence: confidence,
                responseTimeMs: ms,
                hintsUsed: hints,
              )
              .rating;

      expect(rate(), 4);
      expect(rate(confidence: 2), 3);
      expect(rate(confidence: null), 3);
      expect(rate(ms: 4001), 3);
      expect(rate(ms: null), 3);
      expect(rate(hints: 1), 3);
    });
  });

  group('ConnectionSmithEngine', () {
    late ConnectionSmithEngine engine;
    setUp(() {
      engine = ConnectionSmithEngine(eventFactory: _FakeEventFactory());
    });

    test('locks examples only below 3 characters and below 20 seconds', () {
      const Map<(String, int), bool> cases = <(String, int), bool>{
        ('', 0): false,
        ('ab', 19999): false,
        ('ab', 20000): true,
        ('abc', 0): true,
        ('   ', 0): false,
        (' ab ', 19999): false,
        ('', 20000): true,
      };
      cases.forEach(((String, int) input, bool expected) {
        expect(
          ConnectionSmithEngine.canRevealExamples(input.$1, input.$2),
          expected,
          reason: '$input',
        );
      });
    });

    test('builds the impulse from interests and languages', () {
      SmithImpulse impulse({
        List<String> interests = const <String>[],
        List<String> languages = const <String>[],
        int round = 0,
      }) =>
          ConnectionSmithEngine.impulse(
            chunk: _chunk,
            task: _smithTask,
            profile: UserKnowledgeProfile(
              profileId: 'p',
              interests: interests,
              knownLanguages: languages,
              updatedAtUtc: 0,
            ),
            round: round,
          );

      const List<String> interests = <String>['Kochen', 'Fußball'];
      final SmithImpulse first =
          impulse(interests: interests, languages: <String>['Deutsch']);
      expect(first.promptMd, 'Bau eine Brücke.');
      expect(first.personalMd, contains('Kochen'));
      expect(first.personalMd, contains('Deutsch'));
      expect(first.personalMd, contains('el pato'));
      expect(first.concreteMd, isNull);
      expect(
        impulse(interests: interests, round: 1).personalMd,
        contains('Fußball'),
      );
      expect(
        impulse(interests: interests, round: 2).personalMd,
        contains('Kochen'),
      );
      expect(impulse(interests: <String>[' ']).personalMd, contains('Alltag'));
    });

    test('guides abstract terms to an everyday example', () {
      final SmithImpulse impulse = ConnectionSmithEngine.impulse(
        chunk: _chunk,
        task: TaskVariant(
          taskId: 't',
          gameType: GameType.connectionSmith,
          phase: ReviewPhase.leechRehab,
          estimatedSeconds: 65,
          payload: const <String, Object?>{
            'prompt_md': 'p',
            'abstract_hint_md': 'Denk an eine Szene beim Bäcker.',
          },
        ),
        profile: const UserKnowledgeProfile(profileId: 'p', updatedAtUtc: 0),
      );

      expect(impulse.concreteMd, 'Denk an eine Szene beim Bäcker.');
    });

    test('an own connection updates the card and starts the learning step', () {
      final SmithResult result = engine.anchorOwnConnection(
        chunkId: 'el_pato',
        connectionWord: ' Pate ',
        customConnectionMd: ' Mein Pate hat eine Ente. ',
        elapsedMs: 31000,
        taskId: 'smith_1',
      );

      expect(
        result.cardState,
        const MnemonicCardState(
          chunkId: 'el_pato',
          selectedConnectionWord: 'Pate',
          customConnectionMd: 'Mein Pate hat eine Ente.',
          deviceId: 'device_a',
          updatedAtUtc: _startUtc,
        ),
      );
      expect(result.event.phase, ReviewPhase.comprehension);
      expect(result.event.outcome, ReviewOutcome.passed);
      expect(result.event.fsrsRating, isNull);
      expect(result.event.elaborationTimeMs, 31000);
      expect(result.event.taskId, 'smith_1');

      final UserProgressState next =
          _apply(_state(LifecycleState.introduced), result.event);
      expect(next.lifecycleState, LifecycleState.inSrs);
      expect(next.nextReviewUtc, _startUtc + 600);
    });

    test('an empty own connection is rejected', () {
      expect(
        () => engine.anchorOwnConnection(
          chunkId: 'el_pato',
          customConnectionMd: '  ',
          elapsedMs: 0,
        ),
        throwsArgumentError,
      );
    });

    test('an example replaces the connection but keeps the story', () {
      const MnemonicCardState previous = MnemonicCardState(
        chunkId: 'el_pato',
        selectedConnectionWord: 'alt',
        customConnectionMd: 'alt',
        elaboratedStoryMd: 'Geschichte',
        sensoryTags: <String>['sound', 'touch'],
        deviceId: 'device_b',
        updatedAtUtc: 1,
      );
      final SmithResult result = engine.anchorExample(
        chunkId: 'el_pato',
        example: _chunk.exampleConnections.first,
        userInput: '',
        elapsedMs: 20000,
        previous: previous,
      );

      expect(
        result.cardState,
        const MnemonicCardState(
          chunkId: 'el_pato',
          selectedConnectionWord: 'Pate',
          elaboratedStoryMd: 'Geschichte',
          sensoryTags: <String>['sound', 'touch'],
          deviceId: 'device_a',
          updatedAtUtc: _startUtc,
        ),
      );
      expect(result.event.phase, ReviewPhase.comprehension);
      expect(result.event.fsrsRating, isNull);
    });

    test('an example cannot be chosen while it is locked', () {
      expect(
        () => engine.anchorExample(
          chunkId: 'el_pato',
          example: _chunk.exampleConnections.first,
          userInput: 'ab',
          elapsedMs: 19999,
        ),
        throwsStateError,
      );
    });

    test('a card of another chunk is rejected', () {
      expect(
        () => engine.anchorOwnConnection(
          chunkId: 'el_pato',
          customConnectionMd: 'x',
          elapsedMs: 0,
          previous: const MnemonicCardState(
            chunkId: 'la_casa',
            deviceId: 'd',
            updatedAtUtc: 0,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('a story needs text and two different known sensory tags', () {
      const Map<(String, String), bool> cases = <(String, String), bool>{
        ('Geschichte', 'sound,touch'): true,
        ('Geschichte', 'sound'): false,
        ('Geschichte', 'sound,sound'): false,
        ('Geschichte', 'sound,touch,magic'): false,
        ('  ', 'sound,touch'): false,
      };
      cases.forEach(((String, String) input, bool expected) {
        final List<String> tags = input.$2.split(',');
        expect(
          ConnectionSmithEngine.canCompleteStory(input.$1, tags),
          expected,
          reason: '$input',
        );
        if (!expected) {
          expect(
            () => engine.completeStory(
              chunkId: 'el_pato',
              elaboratedStoryMd: input.$1,
              sensoryTags: tags,
              elapsedMs: 0,
            ),
            throwsArgumentError,
          );
        }
      });
    });

    test('a finished story rehabilitates a leech and keeps the connection', () {
      final SmithResult result = engine.completeStory(
        chunkId: 'el_pato',
        elaboratedStoryMd: ' Die Ente quakt. ',
        sensoryTags: <String>['touch', 'movement'],
        elapsedMs: 42000,
        previous: const MnemonicCardState(
          chunkId: 'el_pato',
          selectedConnectionWord: 'Pate',
          deviceId: 'device_a',
          updatedAtUtc: 1,
        ),
      );

      expect(result.cardState.selectedConnectionWord, 'Pate');
      expect(result.cardState.elaboratedStoryMd, 'Die Ente quakt.');
      expect(result.cardState.sensoryTags, <String>['movement', 'touch']);
      expect(result.event.phase, ReviewPhase.leechRehab);
      expect(result.event.outcome, ReviewOutcome.passed);
      expect(result.event.fsrsRating, isNull);
      expect(result.event.elaborationTimeMs, 42000);

      final UserProgressState next =
          _apply(_state(LifecycleState.leechPaused), result.event);
      expect(next.lifecycleState, LifecycleState.inSrs);
      expect(next.lapsesSinceLeech, 0);
    });
  });

  group('ClozeBuilderEngine', () {
    ClozeBuilderEngine engine({int learningStepIndex = 1, TaskVariant? task}) =>
        ClozeBuilderEngine(
          chunk: _chunk,
          task: task ?? _clozeTask,
          learningStepIndex: learningStepIndex,
          eventFactory: _FakeEventFactory(),
        );

    test('offers the word bank only in the learning step', () {
      expect(engine(learningStepIndex: 0).input, ClozeInput.wordBank);
      expect(engine().input, ClozeInput.freeText);
      expect(engine(learningStepIndex: 2).input, ClozeInput.freeText);
    });

    test('falls back to free text without a word bank', () {
      final TaskVariant task = TaskVariant(
        taskId: 't',
        gameType: GameType.clozeBuilder,
        phase: ReviewPhase.srsRecall,
        estimatedSeconds: 20,
        payload: const <String, Object?>{
          'prompt_md': 'p',
          'expected_answer': 'a',
        },
      );

      expect(
        engine(learningStepIndex: 0, task: task).input,
        ClozeInput.freeText,
      );
    });

    test('shuffles the word bank repeatably without losing a chip', () {
      final ClozeBuilderEngine cloze = engine(learningStepIndex: 0);
      final Set<String> firstChips = <String>{
        for (int seed = 0; seed < 20; seed++)
          cloze.shuffledWordBank(math.Random(seed)).first,
      };

      expect(firstChips.length, greaterThan(1));
      expect(
        cloze.shuffledWordBank(math.Random(7)),
        cloze.shuffledWordBank(math.Random(7)),
      );
      expect(
        cloze.shuffledWordBank(math.Random(7)),
        unorderedEquals(cloze.payload.wordBank),
      );
    });

    test('explains pairs of the chunk and distractors of the task', () {
      final ClozeResult pair = engine().submit(answer: 'la pata', elapsedMs: 1);
      final ClozeResult distractor =
          engine().submit(answer: 'el plato', elapsedMs: 1);

      expect(pair.evaluation.feedbackMd, 'La pata ist die Pfote.');
      expect(distractor.evaluation.feedbackMd, 'El plato ist der Teller.');
      for (final ClozeResult result in <ClozeResult>[pair, distractor]) {
        expect(result.event.fsrsRating, 1);
        expect(result.event.outcome, ReviewOutcome.failed);
      }
    });

    test('creates a recall event that the applier accepts', () {
      final ReviewEvent event = engine()
          .submit(answer: 'el pato', elapsedMs: 3000, confidence: 3)
          .event;

      expect(event.phase, ReviewPhase.srsRecall);
      expect(event.outcome, ReviewOutcome.passed);
      expect(event.fsrsRating, 4);
      expect(event.confidenceLevel, 3);
      expect(event.elaborationTimeMs, 3000);
      expect(event.chunkId, 'el_pato');
      expect(event.taskId, 'cloze_1');
      expect(
        _apply(_state(LifecycleState.inSrs, learningStepIndex: 1), event).reps,
        1,
      );
    });

    test('word bank and used hints never lead to easy', () {
      int rate(ClozeBuilderEngine cloze, {int hintsUsed = 0}) => cloze
          .submit(
            answer: 'el pato',
            elapsedMs: 1000,
            confidence: 3,
            hintsUsed: hintsUsed,
          )
          .evaluation
          .rating;

      expect(rate(engine(learningStepIndex: 0)), 3);
      expect(rate(engine(), hintsUsed: 1), 3);
    });

    test('rejects a task of another game', () {
      expect(() => engine(task: _smithTask), throwsArgumentError);
    });
  });
}
