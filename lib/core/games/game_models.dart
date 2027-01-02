import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/session/sensory_cue_resolver.dart';

/// Values allowed in `task_variants.game_type`.
abstract final class GameType {
  static const String connectionSmith = 'connection_smith';
  static const String clozeBuilder = 'cloze_builder';
  static const String deepMatchMemory = 'deep_match_memory';
  static const String conceptSorter = 'concept_sorter';
  static const String sequenceBuilder = 'sequence_builder';
  static const String errorDetective = 'error_detective';
  static const String labelingGame = 'labeling_game';
  static const String reverseRecall = 'reverse_recall';
  static const String miniFeynman = 'mini_feynman';
}

/// Creates [ReviewEvent]s for the game engines.
///
/// The implementation owns everything an engine must not read itself: clock,
/// random ids, `deviceId` and `paramSetId`.
abstract interface class ReviewEventFactory {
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
  });
}

/// One curated entry of `example_connections`.
class ExampleConnection {
  const ExampleConnection({required this.keyword, required this.bridgeMd});

  factory ExampleConnection.fromMap(Map<String, Object?> map) {
    return ExampleConnection(
      keyword: map['keyword']! as String,
      bridgeMd: map['bridge_md']! as String,
    );
  }

  final String keyword;
  final String bridgeMd;

  Map<String, Object?> toMap() {
    return <String, Object?>{'keyword': keyword, 'bridge_md': bridgeMd};
  }
}

/// One entry of `strict_minimal_pairs`: a close but wrong answer.
class StrictMinimalPair {
  const StrictMinimalPair({
    required this.distractor,
    required this.whyWrongMd,
  });

  factory StrictMinimalPair.fromMap(Map<String, Object?> map) {
    return StrictMinimalPair(
      distractor: map['distractor']! as String,
      whyWrongMd: map['why_wrong_md']! as String,
    );
  }

  final String distractor;
  final String whyWrongMd;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'distractor': distractor,
      'why_wrong_md': whyWrongMd,
    };
  }
}

/// One entry of `memory_pairs`. [level] is `1..3`.
class MemoryPair {
  const MemoryPair({
    required this.level,
    required this.frontMd,
    required this.backMd,
    required this.mismatchRuleMd,
  });

  factory MemoryPair.fromMap(Map<String, Object?> map) {
    return MemoryPair(
      level: map['level']! as int,
      frontMd: map['front_md']! as String,
      backMd: map['back_md']! as String,
      mismatchRuleMd: map['mismatch_rule_md']! as String,
    );
  }

  final int level;
  final String frontMd;
  final String backMd;
  final String mismatchRuleMd;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'level': level,
      'front_md': frontMd,
      'back_md': backMd,
      'mismatch_rule_md': mismatchRuleMd,
    };
  }
}

/// One entry of `media_assets`. [type] is `image` or `audio`.
class MediaAsset {
  const MediaAsset({
    required this.type,
    required this.path,
    required this.altText,
  });

  factory MediaAsset.fromMap(Map<String, Object?> map) {
    return MediaAsset(
      type: map['type']! as String,
      path: map['path']! as String,
      altText: map['alt_text']! as String,
    );
  }

  final String type;
  final String path;
  final String altText;

  Map<String, Object?> toMap() {
    return <String, Object?>{'type': type, 'path': path, 'alt_text': altText};
  }
}

/// One entry of `task_variants`. The payload keys depend on [gameType].
class TaskVariant {
  TaskVariant({
    required this.taskId,
    required this.gameType,
    required this.phase,
    required this.estimatedSeconds,
    required Map<String, Object?> payload,
  }) : payload = Map<String, Object?>.unmodifiable(payload);

  factory TaskVariant.fromMap(Map<String, Object?> map) {
    return TaskVariant(
      taskId: map['task_id']! as String,
      gameType: map['game_type']! as String,
      phase: map['phase']! as String,
      estimatedSeconds: map['estimated_seconds']! as int,
      payload: _asMap(map['payload']),
    );
  }

  final String taskId;
  final String gameType;
  final String phase;
  final int estimatedSeconds;
  final Map<String, Object?> payload;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'task_id': taskId,
      'game_type': gameType,
      'phase': phase,
      'estimated_seconds': estimatedSeconds,
      'payload': payload,
    };
  }
}

/// Payload of `cloze_builder` and `reverse_recall` tasks.
class ClozePayload {
  ClozePayload({
    required this.promptMd,
    required this.expectedAnswer,
    List<String> wordBank = const <String>[],
    List<StrictMinimalPair> distractors = const <StrictMinimalPair>[],
    List<String> hints = const <String>[],
  })  : wordBank = List<String>.unmodifiable(wordBank),
        distractors = List<StrictMinimalPair>.unmodifiable(distractors),
        hints = List<String>.unmodifiable(hints);

  factory ClozePayload.fromMap(Map<String, Object?> map) {
    return ClozePayload(
      promptMd: map['prompt_md']! as String,
      expectedAnswer: map['expected_answer']! as String,
      wordBank: _strings(map['word_bank']),
      distractors: _list(
        map['distractors'],
        (Map<String, Object?> entry) => StrictMinimalPair(
          distractor: entry['text']! as String,
          whyWrongMd: entry['why_wrong_md']! as String,
        ),
      ),
      hints: _strings(map['hints']),
    );
  }

  final String promptMd;
  final String expectedAnswer;
  final List<String> wordBank;

  /// Stored as `text` and `why_wrong_md` in the payload.
  final List<StrictMinimalPair> distractors;
  final List<String> hints;
}

/// A learning unit as described by `schemas/micro_chunk.schema.json`.
class MicroChunk {
  MicroChunk({
    required this.chunkId,
    required this.conceptId,
    required this.moduleId,
    required this.title,
    required this.explanationMd,
    required this.contextMd,
    required this.contentVersion,
    required this.contentHash,
    this.status = 'active',
    List<String> prerequisites = const <String>[],
    List<String> tags = const <String>[],
    required List<ExampleConnection> exampleConnections,
    required List<SensoryCue> sensoryCues,
    List<StrictMinimalPair> strictMinimalPairs = const <StrictMinimalPair>[],
    required List<MemoryPair> memoryPairs,
    List<MediaAsset> mediaAssets = const <MediaAsset>[],
    required List<TaskVariant> taskVariants,
  })  : prerequisites = List<String>.unmodifiable(prerequisites),
        tags = List<String>.unmodifiable(tags),
        exampleConnections =
            List<ExampleConnection>.unmodifiable(exampleConnections),
        sensoryCues = List<SensoryCue>.unmodifiable(sensoryCues),
        strictMinimalPairs =
            List<StrictMinimalPair>.unmodifiable(strictMinimalPairs),
        memoryPairs = List<MemoryPair>.unmodifiable(memoryPairs),
        mediaAssets = List<MediaAsset>.unmodifiable(mediaAssets),
        taskVariants = List<TaskVariant>.unmodifiable(taskVariants);

  factory MicroChunk.fromMap(Map<String, Object?> map) {
    return MicroChunk(
      chunkId: map['chunk_id']! as String,
      conceptId: map['concept_id']! as String,
      moduleId: map['module_id']! as String,
      title: map['title']! as String,
      explanationMd: map['explanation_md']! as String,
      contextMd: map['context_md']! as String,
      contentVersion: map['content_version']! as String,
      contentHash: map['content_hash']! as String,
      status: map['status']! as String,
      prerequisites: _strings(map['prerequisites']),
      tags: _strings(map['tags']),
      exampleConnections:
          _list(map['example_connections'], ExampleConnection.fromMap),
      sensoryCues: _list(map['sensory_cues'], SensoryCue.fromMap),
      strictMinimalPairs:
          _list(map['strict_minimal_pairs'], StrictMinimalPair.fromMap),
      memoryPairs: _list(map['memory_pairs'], MemoryPair.fromMap),
      mediaAssets: _list(map['media_assets'], MediaAsset.fromMap),
      taskVariants: _list(map['task_variants'], TaskVariant.fromMap),
    );
  }

  final String chunkId;
  final String conceptId;
  final String moduleId;
  final String title;
  final String explanationMd;
  final String contextMd;
  final String contentVersion;
  final String contentHash;
  final String status;
  final List<String> prerequisites;
  final List<String> tags;
  final List<ExampleConnection> exampleConnections;
  final List<SensoryCue> sensoryCues;
  final List<StrictMinimalPair> strictMinimalPairs;
  final List<MemoryPair> memoryPairs;
  final List<MediaAsset> mediaAssets;
  final List<TaskVariant> taskVariants;

  /// Writes exactly the schema keys. The optional `tags` key is left out when
  /// there are no tags.
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'chunk_id': chunkId,
      'concept_id': conceptId,
      'module_id': moduleId,
      'title': title,
      'explanation_md': explanationMd,
      'context_md': contextMd,
      'content_version': contentVersion,
      'content_hash': contentHash,
      'status': status,
      'prerequisites': prerequisites,
      if (tags.isNotEmpty) 'tags': tags,
      'example_connections': <Object?>[
        for (final ExampleConnection e in exampleConnections) e.toMap(),
      ],
      'sensory_cues': <Object?>[
        for (final SensoryCue e in sensoryCues) e.toMap(),
      ],
      'strict_minimal_pairs': <Object?>[
        for (final StrictMinimalPair e in strictMinimalPairs) e.toMap(),
      ],
      'memory_pairs': <Object?>[
        for (final MemoryPair e in memoryPairs) e.toMap(),
      ],
      'media_assets': <Object?>[
        for (final MediaAsset e in mediaAssets) e.toMap(),
      ],
      'task_variants': <Object?>[
        for (final TaskVariant e in taskVariants) e.toMap(),
      ],
    };
  }
}

Map<String, Object?> _asMap(Object? value) =>
    (value! as Map<Object?, Object?>).cast<String, Object?>();

List<String> _strings(Object? value) => <String>[
      for (final Object? entry in (value as List<Object?>?) ?? <Object?>[])
        entry! as String,
    ];

List<T> _list<T>(Object? value, T Function(Map<String, Object?>) fromMap) =>
    <T>[
      for (final Object? entry in (value as List<Object?>?) ?? <Object?>[])
        fromMap(_asMap(entry)),
    ];
