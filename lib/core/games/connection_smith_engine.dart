import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/games/game_models.dart';
import 'package:lernapp/core/session/sensory_cue_resolver.dart';

/// Prompt texts for phase 1 and for the story of phase 3.
class SmithImpulse {
  const SmithImpulse({
    required this.promptMd,
    required this.personalMd,
    this.concreteMd,
  });

  /// Curated task prompt.
  final String promptMd;

  /// Thinking impulse built from the learner's interests and languages.
  final String personalMd;

  /// Everyday example for abstract terms, `null` for concrete ones.
  final String? concreteMd;
}

/// New mnemonic card and the event that belongs to it.
class SmithResult {
  const SmithResult({required this.cardState, required this.event});

  final MnemonicCardState cardState;
  final ReviewEvent event;
}

/// Rules of the connection and story smith according to SPEC_V4.md Teil 2.4.
class ConnectionSmithEngine {
  const ConnectionSmithEngine({required ReviewEventFactory eventFactory})
      : _eventFactory = eventFactory;

  final ReviewEventFactory _eventFactory;

  static const int minInputLength = 3;
  static const int thinkingTimeMs = 20000;
  static const int minSensoryTags = 2;

  /// Phase 1: examples stay hidden until the learner typed
  /// [minInputLength] characters or thought for [thinkingTimeMs].
  static bool canRevealExamples(String userInput, int elapsedMs) =>
      userInput.trim().length >= minInputLength || elapsedMs >= thinkingTimeMs;

  /// Phase 3: a story needs text and at least [minSensoryTags] different tags.
  static bool canCompleteStory(
    String elaboratedStoryMd,
    Iterable<String> sensoryTags,
  ) =>
      elaboratedStoryMd.trim().isNotEmpty &&
      sensoryTags.toSet().length >= minSensoryTags &&
      sensoryTags.every(SensoryChannel.all.contains);

  /// Impulse for [chunk]. [round] picks another interest when the learner asks
  /// for a new idea.
  static SmithImpulse impulse({
    required MicroChunk chunk,
    required TaskVariant task,
    required UserKnowledgeProfile profile,
    int round = 0,
  }) {
    final String term = chunk.title;
    final List<String> interests = _filled(profile.interests);
    final List<String> languages = _filled(profile.knownLanguages);
    return SmithImpulse(
      promptMd: task.payload['prompt_md']! as String,
      personalMd: <String>[
        if (interests.isNotEmpty)
          'Was aus deinem Thema „${interests[round % interests.length]}“ '
              'erinnert dich an „$term“?',
        if (languages.isNotEmpty)
          'Klingt „$term“ wie ein Wort, das du schon kennst '
              '(${languages.join(', ')})?',
        if (interests.isEmpty && languages.isEmpty)
          'Woran aus deinem Alltag erinnert dich „$term“?',
      ].join(' '),
      concreteMd: task.payload['abstract_hint_md'] as String?,
    );
  }

  /// Phase 2 with the learner's own connection.
  SmithResult anchorOwnConnection({
    required String chunkId,
    required String customConnectionMd,
    String connectionWord = '',
    required int elapsedMs,
    String? taskId,
    MnemonicCardState? previous,
  }) {
    final String connection = customConnectionMd.trim();
    if (connection.isEmpty) {
      throw ArgumentError.value(
        customConnectionMd,
        'customConnectionMd',
        'Must not be empty.',
      );
    }
    return _anchor(
      chunkId: chunkId,
      word: connectionWord.trim(),
      customMd: connection,
      elapsedMs: elapsedMs,
      taskId: taskId,
      previous: previous,
    );
  }

  /// Phase 2 with a curated [example].
  ///
  /// Throws a [StateError] while [canRevealExamples] is `false`.
  SmithResult anchorExample({
    required String chunkId,
    required ExampleConnection example,
    required String userInput,
    required int elapsedMs,
    String? taskId,
    MnemonicCardState? previous,
  }) {
    if (!canRevealExamples(userInput, elapsedMs)) {
      throw StateError('Examples for $chunkId are still locked.');
    }
    return _anchor(
      chunkId: chunkId,
      word: example.keyword,
      customMd: '',
      elapsedMs: elapsedMs,
      taskId: taskId,
      previous: previous,
    );
  }

  /// Phase 3: stores the story of a leech card or of an optional deep dive.
  ///
  /// On a card that is not `LEECH_PAUSED` the event leaves the FSRS state as
  /// it is.
  SmithResult completeStory({
    required String chunkId,
    required String elaboratedStoryMd,
    required Iterable<String> sensoryTags,
    required int elapsedMs,
    String? taskId,
    MnemonicCardState? previous,
  }) {
    if (!canCompleteStory(elaboratedStoryMd, sensoryTags)) {
      throw ArgumentError(
        'A story needs text and at least $minSensoryTags different tags of '
        '${SensoryChannel.all}.',
      );
    }
    final Set<String> chosen = sensoryTags.toSet();
    return _finish(
      chunkId: chunkId,
      phase: ReviewPhase.leechRehab,
      elapsedMs: elapsedMs,
      taskId: taskId,
      previous: previous,
      update: (MnemonicCardState card) => card.copyWith(
        elaboratedStoryMd: elaboratedStoryMd.trim(),
        sensoryTags: List<String>.unmodifiable(
          SensoryChannel.all.where(chosen.contains),
        ),
      ),
    );
  }

  SmithResult _anchor({
    required String chunkId,
    required String word,
    required String customMd,
    required int elapsedMs,
    required String? taskId,
    required MnemonicCardState? previous,
  }) {
    return _finish(
      chunkId: chunkId,
      phase: ReviewPhase.comprehension,
      elapsedMs: elapsedMs,
      taskId: taskId,
      previous: previous,
      update: (MnemonicCardState card) => card.copyWith(
        selectedConnectionWord: word,
        customConnectionMd: customMd,
      ),
    );
  }

  /// The card takes device and time from the event, so no clock is read here.
  SmithResult _finish({
    required String chunkId,
    required String phase,
    required int elapsedMs,
    required String? taskId,
    required MnemonicCardState? previous,
    required MnemonicCardState Function(MnemonicCardState) update,
  }) {
    if (previous != null && previous.chunkId != chunkId) {
      throw ArgumentError.value(
        previous.chunkId,
        'previous.chunkId',
        'Must be $chunkId.',
      );
    }
    final ReviewEvent event = _eventFactory.create(
      chunkId: chunkId,
      phase: phase,
      outcome: ReviewOutcome.passed,
      elaborationTimeMs: elapsedMs,
      taskId: taskId,
    );
    final MnemonicCardState base = previous ??
        MnemonicCardState(
          chunkId: chunkId,
          deviceId: event.deviceId,
          updatedAtUtc: event.timestampUtc,
        );
    return SmithResult(
      cardState: update(base).copyWith(
        deviceId: event.deviceId,
        updatedAtUtc: event.timestampUtc,
      ),
      event: event,
    );
  }

  static List<String> _filled(List<String> values) => <String>[
        for (final String value in values)
          if (value.trim().isNotEmpty) value.trim(),
      ];
}
