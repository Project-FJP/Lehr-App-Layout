import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/games/game_models.dart';

/// One example that belongs to exactly one category.
class SorterItem {
  const SorterItem({
    required this.chunkId,
    required this.textMd,
    required this.correctCategory,
    required this.whyWrongMd,
  });

  factory SorterItem.fromMap(Map<String, Object?> map) {
    return SorterItem(
      chunkId: map['chunk_id']! as String,
      textMd: map['text_md']! as String,
      correctCategory: map['correct_category']! as String,
      whyWrongMd: map['why_wrong_md']! as String,
    );
  }

  final String chunkId;
  final String textMd;
  final String correctCategory;
  final String whyWrongMd;
}

/// Result of one assignment.
class SorterTurn {
  const SorterTurn({required this.isCorrect, this.whyWrongMd});

  final bool isCorrect;

  /// Explanation for the learner, `null` when [isCorrect].
  final String? whyWrongMd;
}

/// Sorts examples into confusable categories according to SPEC_V4.md Teil 2.4.
///
/// Every chunk in the payload gets an `srs_recall` event, so the caller passes
/// only tasks whose chunks are all `IN_SRS` or `MASTERED`.
class ConceptSorterEngine {
  ConceptSorterEngine({
    required TaskVariant task,
    required String sessionGroupId,
    required ReviewEventFactory eventFactory,
    required math.Random random,
  })  : _taskId = task.taskId,
        _sessionGroupId = sessionGroupId,
        _eventFactory = eventFactory,
        categories = List<String>.unmodifiable(
          _listOf(task, 'categories').cast<String>(),
        ),
        items = List<SorterItem>.unmodifiable(
          _interleave(
            <SorterItem>[
              for (final Object? entry in _listOf(task, 'items'))
                SorterItem.fromMap(
                  (entry! as Map<Object?, Object?>).cast<String, Object?>(),
                ),
            ],
            random,
          ),
        ) {
    _require(
      categories.length >= minCategories &&
          categories.length <= maxCategories &&
          categories.toSet().length == categories.length,
      'needs $minCategories to $maxCategories different categories',
    );
    _require(
      items.length >= minItems && items.length <= maxItems,
      'needs $minItems to $maxItems items',
    );
    _require(
      items.every((SorterItem i) => categories.contains(i.correctCategory)),
      'has an item with an unknown category',
    );
  }

  static const int minCategories = 2;
  static const int maxCategories = 3;
  static const int minItems = 4;
  static const int maxItems = 6;
  static const int _maxRun = 2;
  static const int _maxShuffles = 100;

  final String _taskId;
  final String _sessionGroupId;
  final ReviewEventFactory _eventFactory;
  final List<String> categories;

  /// Examples in display order, with the categories mixed.
  final List<SorterItem> items;

  final Set<int> _solved = <int>{};
  final Map<String, int> _mistakes = <String, int>{};
  int? _selected;
  bool _finished = false;

  int? get selectedIndex => _selected;
  Set<int> get solvedIndexes => Set<int>.unmodifiable(_solved);
  bool get isComplete => _solved.length == items.length;

  /// First tap: chooses the item at [index] of [items].
  void selectItem(int index) {
    RangeError.checkValidIndex(index, items, 'index');
    if (_solved.contains(index)) {
      throw StateError('Item $index is already sorted.');
    }
    _selected = index;
  }

  /// Second tap: puts the chosen item into [category].
  ///
  /// After a mistake the item stays chosen for another try.
  SorterTurn assignCategory(String category) {
    final int? index = _selected;
    if (index == null) throw StateError('Select an item first.');
    if (!categories.contains(category)) {
      throw ArgumentError.value(category, 'category', 'Unknown category.');
    }
    final SorterItem item = items[index];
    if (category != item.correctCategory) {
      _mistakes[item.chunkId] = (_mistakes[item.chunkId] ?? 0) + 1;
      return SorterTurn(isCorrect: false, whyWrongMd: item.whyWrongMd);
    }
    _solved.add(index);
    _selected = null;
    return const SorterTurn(isCorrect: true);
  }

  /// Creates one event per chunk. The mistakes of all its items add up.
  ///
  /// [elapsedMs] is split evenly between the chunks.
  List<ReviewEvent> finish({required int elapsedMs}) {
    if (!isComplete) throw StateError('Sort all items first.');
    if (_finished) throw StateError('The events already exist.');
    _finished = true;
    final List<String> chunkIds =
        <String>{for (final SorterItem i in items) i.chunkId}.toList();
    final int share = elapsedMs ~/ chunkIds.length;
    return List<ReviewEvent>.unmodifiable(<ReviewEvent>[
      for (final String chunkId in chunkIds)
        _eventFactory.create(
          chunkId: chunkId,
          phase: ReviewPhase.srsRecall,
          outcome: _ratingOf(chunkId) == FsrsRating.again
              ? ReviewOutcome.failed
              : ReviewOutcome.passed,
          fsrsRating: _ratingOf(chunkId),
          elaborationTimeMs: chunkId == chunkIds.first
              ? elapsedMs - share * (chunkIds.length - 1)
              : share,
          taskId: _taskId,
          sessionGroupId: _sessionGroupId,
        ),
    ]);
  }

  int _ratingOf(String chunkId) => switch (_mistakes[chunkId] ?? 0) {
        0 => FsrsRating.good,
        1 => FsrsRating.hard,
        _ => FsrsRating.again,
      };

  /// Shuffles until no category comes more than [_maxRun] times in a row.
  ///
  /// Strict alternation would give the next answer away. If the items do not
  /// allow [_maxRun], the best of [_maxShuffles] orders is used.
  static List<SorterItem> _interleave(
    List<SorterItem> source,
    math.Random random,
  ) {
    List<SorterItem> best = source.toList()..shuffle(random);
    for (int i = 1; i < _maxShuffles && _longestRun(best) > _maxRun; i++) {
      final List<SorterItem> next = source.toList()..shuffle(random);
      if (_longestRun(next) < _longestRun(best)) best = next;
    }
    return best;
  }

  static int _longestRun(List<SorterItem> order) {
    int longest = 0;
    int run = 0;
    String? previous;
    for (final SorterItem item in order) {
      run = item.correctCategory == previous ? run + 1 : 1;
      previous = item.correctCategory;
      longest = math.max(longest, run);
    }
    return longest;
  }

  static List<Object?> _listOf(TaskVariant task, String key) {
    if (task.gameType != GameType.conceptSorter) {
      throw ArgumentError.value(
        task.gameType,
        'task.gameType',
        'Must be ${GameType.conceptSorter}.',
      );
    }
    return task.payload[key]! as List<Object?>;
  }

  void _require(bool condition, String message) {
    if (!condition) throw ArgumentError('Task $_taskId $message.');
  }
}
