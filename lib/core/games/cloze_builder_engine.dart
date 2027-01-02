import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/games/game_models.dart';
import 'package:lernapp/core/games/text_answer_evaluator.dart';

/// How the learner answers a cloze task.
enum ClozeInput { wordBank, freeText }

/// Evaluated answer and the event that belongs to it.
class ClozeResult {
  const ClozeResult({required this.evaluation, required this.event});

  final TextAnswerEvaluation evaluation;
  final ReviewEvent event;
}

/// One cloze task of a chunk according to SPEC_V4.md Teil 2.4.
class ClozeBuilderEngine {
  ClozeBuilderEngine({
    required MicroChunk chunk,
    required TaskVariant task,
    required int learningStepIndex,
    required ReviewEventFactory eventFactory,
    TextAnswerEvaluator evaluator = const TextAnswerEvaluator(),
  })  : _chunk = chunk,
        _taskId = task.taskId,
        _eventFactory = eventFactory,
        _evaluator = evaluator,
        payload = _payloadOf(task),
        _isLearningStep = learningStepIndex == 0;

  final MicroChunk _chunk;
  final String _taskId;
  final ReviewEventFactory _eventFactory;
  final TextAnswerEvaluator _evaluator;
  final bool _isLearningStep;
  final ClozePayload payload;

  /// Word bank in the 10-minute learning step, free text in every later recall.
  /// Without a word bank in the content the learning step uses free text too.
  ClozeInput get input => _isLearningStep && payload.wordBank.isNotEmpty
      ? ClozeInput.wordBank
      : ClozeInput.freeText;

  /// Word bank chips in an order that [random] decides.
  List<String> shuffledWordBank(math.Random random) =>
      payload.wordBank.toList()..shuffle(random);

  /// Rates [answer] and creates the `srs_recall` event.
  ///
  /// The word bank counts as a hint, so it never leads to `Easy (4)`.
  ClozeResult submit({
    required String answer,
    required int elapsedMs,
    int? confidence,
    int hintsUsed = 0,
  }) {
    final TextAnswerEvaluation evaluation = _evaluator.evaluate(
      userAnswer: answer,
      expectedAnswer: payload.expectedAnswer,
      wrongAnswers: <StrictMinimalPair>[
        ..._chunk.strictMinimalPairs,
        ...payload.distractors,
      ],
      confidence: confidence,
      responseTimeMs: elapsedMs,
      hintsUsed: input == ClozeInput.wordBank ? hintsUsed + 1 : hintsUsed,
    );
    return ClozeResult(
      evaluation: evaluation,
      event: _eventFactory.create(
        chunkId: _chunk.chunkId,
        phase: ReviewPhase.srsRecall,
        outcome: evaluation.isMissed
            ? ReviewOutcome.failed
            : ReviewOutcome.passed,
        fsrsRating: evaluation.rating,
        confidenceLevel: confidence,
        elaborationTimeMs: elapsedMs,
        taskId: _taskId,
      ),
    );
  }

  static ClozePayload _payloadOf(TaskVariant task) {
    if (task.gameType != GameType.clozeBuilder) {
      throw ArgumentError.value(
        task.gameType,
        'task.gameType',
        'Must be ${GameType.clozeBuilder}.',
      );
    }
    return ClozePayload.fromMap(task.payload);
  }
}
