import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';
import 'package:lernapp/core/games/game_models.dart';
import 'package:lernapp/core/games/text_answer_evaluator.dart';

/// A chunk on the board with its current learning state.
class MemoryEntry {
  const MemoryEntry({required this.chunk, required this.state});

  final MicroChunk chunk;
  final UserProgressState state;
}

enum MemorySide { front, back }

/// One of the 12 cards. All cards lie face up.
class MemoryCard {
  const MemoryCard({
    required this.chunkId,
    required this.side,
    required this.textMd,
    this.audio,
  });

  final String chunkId;
  final MemorySide side;
  final String textMd;

  /// Spoken word, only on the front of level 1 and only if the chunk has one.
  final MediaAsset? audio;
}

/// What a tap on a card did.
enum MemoryMove { selected, cleared, match, mismatch }

class MemoryTurn {
  const MemoryTurn(this.move, {this.mismatchRuleMd});

  final MemoryMove move;

  /// One sentence for the learner, only after a [MemoryMove.mismatch].
  final String? mismatchRuleMd;
}

/// Free question after the sixth pair.
class MemoryTransfer {
  const MemoryTransfer({
    required this.chunkId,
    required this.taskId,
    required this.payload,
  });

  final String chunkId;
  final String taskId;
  final ClozePayload payload;
}

/// Evaluated transfer answer and one event per chunk on the board.
class MemoryResult {
  const MemoryResult({required this.evaluation, required this.events});

  final TextAnswerEvaluation evaluation;
  final List<ReviewEvent> events;
}

/// Memory with 6 pairs of 6 different chunks according to SPEC_V4.md Teil 2.4.
///
/// The constructor throws an [ArgumentError] for a board that could not be
/// played fairly: not exactly 6 chunks, a chunk that is neither `IN_SRS` nor
/// `MASTERED`, a chunk without a pair of [level] or without a free recall task,
/// or two cards with the same text on the same side.
class DeepMatchMemoryEngine {
  DeepMatchMemoryEngine({
    required List<MemoryEntry> entries,
    required this.level,
    required String sessionGroupId,
    required ReviewEventFactory eventFactory,
    required math.Random random,
    TextAnswerEvaluator evaluator = const TextAnswerEvaluator(),
  })  : _sessionGroupId = sessionGroupId,
        _eventFactory = eventFactory,
        _evaluator = evaluator {
    for (final MemoryEntry entry in entries) {
      _addSlot(entry);
    }
    if (entries.length != pairCount || _slots.length != pairCount) {
      throw ArgumentError('A board needs $pairCount different chunks.');
    }
    for (final MemorySide side in MemorySide.values) {
      final Set<String> texts = <String>{
        for (final _Slot slot in _slots.values)
          TextAnswerEvaluator.normalize(slot.textOf(side)),
      };
      if (texts.length != pairCount) {
        throw ArgumentError('Two cards have the same ${side.name} text.');
      }
    }
    cards = List<MemoryCard>.unmodifiable(
      <MemoryCard>[
        for (final _Slot slot in _slots.values)
          for (final MemorySide side in MemorySide.values)
            MemoryCard(
              chunkId: slot.chunk.chunkId,
              side: side,
              textMd: slot.textOf(side),
              audio: level == 1 && side == MemorySide.front
                  ? slot.chunk.mediaAssets
                      .where((MediaAsset a) => a.type == 'audio')
                      .firstOrNull
                  : null,
            ),
      ]..shuffle(random),
    );
  }

  static const int pairCount = 6;

  /// `1` word and meaning, `2` sentence and translation, `3` sentence and
  /// grammar rule.
  final int level;
  final String _sessionGroupId;
  final ReviewEventFactory _eventFactory;
  final TextAnswerEvaluator _evaluator;
  final Map<String, _Slot> _slots = <String, _Slot>{};

  /// Cards in display order.
  late final List<MemoryCard> cards;

  final Set<String> _matched = <String>{};
  int? _selected;
  MemoryTransfer? _transfer;
  bool _finished = false;

  int? get selectedIndex => _selected;
  Set<String> get matchedChunkIds => Set<String>.unmodifiable(_matched);
  Map<String, int> get pairMistakes => <String, int>{
        for (final _Slot slot in _slots.values)
          slot.chunk.chunkId: slot.mistakes,
      };

  /// `null` until all pairs are found.
  MemoryTransfer? get transfer => _transfer;

  /// Handles a tap on the card at [index] of [cards].
  ///
  /// A second card of the same side moves the choice and is no mistake.
  MemoryTurn selectCard(int index) {
    RangeError.checkValidIndex(index, cards, 'index');
    final MemoryCard card = cards[index];
    if (_matched.contains(card.chunkId)) {
      throw StateError('Card $index is already matched.');
    }
    final int? previous = _selected;
    if (previous == index) {
      _selected = null;
      return const MemoryTurn(MemoryMove.cleared);
    }
    if (previous == null || cards[previous].side == card.side) {
      _selected = index;
      return const MemoryTurn(MemoryMove.selected);
    }
    _selected = null;
    final MemoryCard other = cards[previous];
    if (other.chunkId == card.chunkId) {
      _matched.add(card.chunkId);
      if (_matched.length == pairCount) _transfer = _chooseTransfer();
      return const MemoryTurn(MemoryMove.match);
    }
    _slots[card.chunkId]!.mistakes++;
    _slots[other.chunkId]!.mistakes++;
    final MemoryCard front = card.side == MemorySide.front ? card : other;
    return MemoryTurn(
      MemoryMove.mismatch,
      mismatchRuleMd: _slots[front.chunkId]!.pair.mismatchRuleMd,
    );
  }

  /// Rates the transfer answer and creates the 6 `srs_recall` events.
  ///
  /// [elapsedMs] is the time for the transfer question. [boardElapsedMs] is the
  /// time for the pairs and is split evenly between the chunks.
  MemoryResult submitTransfer({
    required String answer,
    required int elapsedMs,
    required int boardElapsedMs,
    int? confidence,
  }) {
    final MemoryTransfer? question = _transfer;
    if (question == null) throw StateError('Find all pairs first.');
    if (_finished) throw StateError('The events already exist.');
    _finished = true;
    final TextAnswerEvaluation evaluation = _evaluator.evaluate(
      userAnswer: answer,
      expectedAnswer: question.payload.expectedAnswer,
      wrongAnswers: <StrictMinimalPair>[
        ..._slots[question.chunkId]!.chunk.strictMinimalPairs,
        ...question.payload.distractors,
      ],
      confidence: confidence,
      responseTimeMs: elapsedMs,
    );
    final int share = boardElapsedMs ~/ pairCount;
    final int rest = boardElapsedMs - share * pairCount;
    return MemoryResult(
      evaluation: evaluation,
      events: List<ReviewEvent>.unmodifiable(<ReviewEvent>[
        for (final _Slot slot in _slots.values)
          if (slot.chunk.chunkId == question.chunkId)
            _recallEvent(
              slot,
              rating: _transferRating(slot.mistakes, evaluation),
              elaborationTimeMs: share + rest + elapsedMs,
              confidence: confidence,
              taskId: question.taskId,
            )
          else
            _recallEvent(
              slot,
              rating: _ratingFor(slot.mistakes),
              elaborationTimeMs: share,
              metadata: const <String, Object?>{
                ReviewEventApplier.recallModeKey:
                    ReviewEventApplier.recallModeMatching,
              },
            ),
      ]),
    );
  }

  ReviewEvent _recallEvent(
    _Slot slot, {
    required int rating,
    required int elaborationTimeMs,
    int? confidence,
    String? taskId,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) =>
      _eventFactory.create(
        chunkId: slot.chunk.chunkId,
        phase: ReviewPhase.srsRecall,
        outcome: rating == FsrsRating.again
            ? ReviewOutcome.failed
            : ReviewOutcome.passed,
        fsrsRating: rating,
        confidenceLevel: confidence,
        elaborationTimeMs: elaborationTimeMs,
        taskId: taskId,
        sessionGroupId: _sessionGroupId,
        metadata: metadata,
      );

  static int _ratingFor(int mistakes) => switch (mistakes) {
        0 => FsrsRating.good,
        1 => FsrsRating.hard,
        _ => FsrsRating.again,
      };

  static int _transferRating(int mistakes, TextAnswerEvaluation evaluation) {
    if (evaluation.isMissed) return FsrsRating.again;
    return mistakes == 0 && evaluation.rating == FsrsRating.easy
        ? FsrsRating.easy
        : _ratingFor(mistakes);
  }

  /// Most mistakes, then lowest stability, then smallest `chunkId`.
  MemoryTransfer _chooseTransfer() {
    final _Slot slot = _slots.values.reduce((_Slot a, _Slot b) {
      int order = b.mistakes.compareTo(a.mistakes);
      if (order == 0) order = a.stability.compareTo(b.stability);
      if (order == 0) order = a.chunk.chunkId.compareTo(b.chunk.chunkId);
      return order <= 0 ? a : b;
    });
    return MemoryTransfer(
      chunkId: slot.chunk.chunkId,
      taskId: slot.task.taskId,
      payload: ClozePayload.fromMap(slot.task.payload),
    );
  }

  void _addSlot(MemoryEntry entry) {
    final MicroChunk chunk = entry.chunk;
    final String id = chunk.chunkId;
    final String lifecycle = entry.state.lifecycleState;
    if (entry.state.chunkId != id) {
      throw ArgumentError('The state of ${entry.state.chunkId} is not for $id.');
    }
    if (lifecycle != LifecycleState.inSrs &&
        lifecycle != LifecycleState.mastered) {
      throw ArgumentError('Chunk $id is $lifecycle and cannot be rated.');
    }
    final MemoryPair? pair =
        chunk.memoryPairs.where((MemoryPair p) => p.level == level).firstOrNull;
    if (pair == null) {
      throw ArgumentError('Chunk $id has no memory pair of level $level.');
    }
    final TaskVariant? task = _recallTask(chunk, GameType.clozeBuilder) ??
        _recallTask(chunk, GameType.reverseRecall);
    if (task == null) {
      throw ArgumentError('Chunk $id has no free recall task.');
    }
    _slots[id] = _Slot(chunk, entry.state.fsrsStability, pair, task);
  }

  static TaskVariant? _recallTask(MicroChunk chunk, String gameType) =>
      chunk.taskVariants
          .where(
            (TaskVariant t) =>
                t.gameType == gameType && t.phase == ReviewPhase.srsRecall,
          )
          .firstOrNull;
}

/// Everything the board knows about one chunk.
class _Slot {
  _Slot(this.chunk, this.stability, this.pair, this.task);

  final MicroChunk chunk;
  final double stability;
  final MemoryPair pair;
  final TaskVariant task;
  int mistakes = 0;

  String textOf(MemorySide side) =>
      side == MemorySide.front ? pair.frontMd : pair.backMd;
}
