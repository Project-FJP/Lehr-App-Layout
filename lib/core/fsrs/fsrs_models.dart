import 'dart:convert';

import 'package:lernapp/core/fsrs/fsrs6_math.dart';

/// Lifecycle states allowed in `user_progress_state.lifecycle_state`.
abstract final class LifecycleState {
  static const String locked = 'LOCKED';
  static const String introduced = 'INTRODUCED';
  static const String inSrs = 'IN_SRS';
  static const String mastered = 'MASTERED';
  static const String leechPaused = 'LEECH_PAUSED';
  static const String archived = 'ARCHIVED';
}

/// Review phases allowed in `review_events.phase`.
abstract final class ReviewPhase {
  static const String comprehension = 'comprehension';
  static const String srsRecall = 'srs_recall';
  static const String leechRehab = 'leech_rehab';
  static const String calibration = 'calibration';
}

/// Review outcomes allowed in `review_events.outcome`.
abstract final class ReviewOutcome {
  static const String passed = 'passed';
  static const String failed = 'failed';
  static const String skipped = 'skipped';
}

/// FSRS-6 rating grades (`1..4`).
abstract final class FsrsRating {
  static const int again = 1;
  static const int hard = 2;
  static const int good = 3;
  static const int easy = 4;
}

/// Model for `fsrs_parameter_sets` table rows.
class FsrsParameterSet {
  FsrsParameterSet({
    required this.paramSetId,
    required this.name,
    required List<double> weights,
    required this.isDefault,
    required this.createdAtUtc,
  }) : weights = List<double>.unmodifiable(weights) {
    if (this.weights.length != Fsrs6Math.expectedWeightCount) {
      throw ArgumentError.value(
        this.weights.length,
        'weights.length',
        'Must contain exactly ${Fsrs6Math.expectedWeightCount} weights.',
      );
    }
  }

  /// Built-in default FSRS-6 weight preset (`fsrs6_default_v1`).
  static final FsrsParameterSet defaultV1 = FsrsParameterSet(
    paramSetId: fsrs6DefaultParamSetId,
    name: 'FSRS-6 Default v1',
    weights: fsrs6DefaultWeights,
    isDefault: true,
    createdAtUtc: 0,
  );

  final String paramSetId;
  final String name;
  final List<double> weights;
  final bool isDefault;
  final int createdAtUtc;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'param_set_id': paramSetId,
      'name': name,
      'weights_json': jsonEncode(weights),
      'is_default': isDefault ? 1 : 0,
      'created_at_utc': createdAtUtc,
    };
  }

  factory FsrsParameterSet.fromMap(Map<String, Object?> map) {
    final List<Object?> rawWeights =
        jsonDecode(map['weights_json']! as String) as List<Object?>;
    return FsrsParameterSet(
      paramSetId: map['param_set_id']! as String,
      name: map['name']! as String,
      weights: rawWeights.map((Object? e) => (e! as num).toDouble()).toList(),
      isDefault: (map['is_default']! as int) == 1,
      createdAtUtc: map['created_at_utc']! as int,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FsrsParameterSet &&
        other.paramSetId == paramSetId &&
        other.name == name &&
        _listEquals(other.weights, weights) &&
        other.isDefault == isDefault &&
        other.createdAtUtc == createdAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        paramSetId,
        name,
        Object.hashAll(weights),
        isDefault,
        createdAtUtc,
      );
}

/// Model for `user_progress_state` table rows.
class UserProgressState {
  const UserProgressState({
    required this.chunkId,
    required this.paramSetId,
    required this.lifecycleState,
    required this.learningStepIndex,
    required this.fsrsStability,
    required this.fsrsDifficulty,
    required this.reps,
    required this.lapsesTotal,
    required this.lapsesSinceLeech,
    required this.lastReviewUtc,
    required this.nextReviewUtc,
    required this.needsRecheck,
    this.lastEventId,
    required this.updatedAtUtc,
  });

  factory UserProgressState.initial({
    required String chunkId,
    required String paramSetId,
    required int updatedAtUtc,
    String lifecycleState = LifecycleState.introduced,
  }) {
    return UserProgressState(
      chunkId: chunkId,
      paramSetId: paramSetId,
      lifecycleState: lifecycleState,
      learningStepIndex: 0,
      fsrsStability: 0.0,
      fsrsDifficulty: 5.0,
      reps: 0,
      lapsesTotal: 0,
      lapsesSinceLeech: 0,
      lastReviewUtc: null,
      nextReviewUtc: null,
      needsRecheck: false,
      lastEventId: null,
      updatedAtUtc: updatedAtUtc,
    );
  }

  final String chunkId;
  final String paramSetId;
  final String lifecycleState;
  final int learningStepIndex;
  final double fsrsStability;
  final double fsrsDifficulty;
  final int reps;
  final int lapsesTotal;
  final int lapsesSinceLeech;
  final int? lastReviewUtc;
  final int? nextReviewUtc;
  final bool needsRecheck;
  final String? lastEventId;
  final int updatedAtUtc;

  UserProgressState copyWith({
    String? chunkId,
    String? paramSetId,
    String? lifecycleState,
    int? learningStepIndex,
    double? fsrsStability,
    double? fsrsDifficulty,
    int? reps,
    int? lapsesTotal,
    int? lapsesSinceLeech,
    int? lastReviewUtc,
    bool clearLastReviewUtc = false,
    int? nextReviewUtc,
    bool clearNextReviewUtc = false,
    bool? needsRecheck,
    String? lastEventId,
    bool clearLastEventId = false,
    int? updatedAtUtc,
  }) {
    return UserProgressState(
      chunkId: chunkId ?? this.chunkId,
      paramSetId: paramSetId ?? this.paramSetId,
      lifecycleState: lifecycleState ?? this.lifecycleState,
      learningStepIndex: learningStepIndex ?? this.learningStepIndex,
      fsrsStability: fsrsStability ?? this.fsrsStability,
      fsrsDifficulty: fsrsDifficulty ?? this.fsrsDifficulty,
      reps: reps ?? this.reps,
      lapsesTotal: lapsesTotal ?? this.lapsesTotal,
      lapsesSinceLeech: lapsesSinceLeech ?? this.lapsesSinceLeech,
      lastReviewUtc: clearLastReviewUtc
          ? null
          : (lastReviewUtc ?? this.lastReviewUtc),
      nextReviewUtc: clearNextReviewUtc
          ? null
          : (nextReviewUtc ?? this.nextReviewUtc),
      needsRecheck: needsRecheck ?? this.needsRecheck,
      lastEventId: clearLastEventId ? null : (lastEventId ?? this.lastEventId),
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'chunk_id': chunkId,
      'param_set_id': paramSetId,
      'lifecycle_state': lifecycleState,
      'learning_step_index': learningStepIndex,
      'fsrs_stability': fsrsStability,
      'fsrs_difficulty': fsrsDifficulty,
      'reps': reps,
      'lapses_total': lapsesTotal,
      'lapses_since_leech': lapsesSinceLeech,
      'last_review_utc': lastReviewUtc,
      'next_review_utc': nextReviewUtc,
      'needs_recheck': needsRecheck ? 1 : 0,
      'last_event_id': lastEventId,
      'updated_at_utc': updatedAtUtc,
    };
  }

  factory UserProgressState.fromMap(Map<String, Object?> map) {
    return UserProgressState(
      chunkId: map['chunk_id']! as String,
      paramSetId: map['param_set_id']! as String,
      lifecycleState: map['lifecycle_state']! as String,
      learningStepIndex: map['learning_step_index']! as int,
      fsrsStability: (map['fsrs_stability']! as num).toDouble(),
      fsrsDifficulty: (map['fsrs_difficulty']! as num).toDouble(),
      reps: map['reps']! as int,
      lapsesTotal: map['lapses_total']! as int,
      lapsesSinceLeech: map['lapses_since_leech']! as int,
      lastReviewUtc: map['last_review_utc'] as int?,
      nextReviewUtc: map['next_review_utc'] as int?,
      needsRecheck: (map['needs_recheck']! as int) == 1,
      lastEventId: map['last_event_id'] as String?,
      updatedAtUtc: map['updated_at_utc']! as int,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProgressState &&
        other.chunkId == chunkId &&
        other.paramSetId == paramSetId &&
        other.lifecycleState == lifecycleState &&
        other.learningStepIndex == learningStepIndex &&
        other.fsrsStability == fsrsStability &&
        other.fsrsDifficulty == fsrsDifficulty &&
        other.reps == reps &&
        other.lapsesTotal == lapsesTotal &&
        other.lapsesSinceLeech == lapsesSinceLeech &&
        other.lastReviewUtc == lastReviewUtc &&
        other.nextReviewUtc == nextReviewUtc &&
        other.needsRecheck == needsRecheck &&
        other.lastEventId == lastEventId &&
        other.updatedAtUtc == updatedAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        chunkId,
        paramSetId,
        lifecycleState,
        learningStepIndex,
        fsrsStability,
        fsrsDifficulty,
        reps,
        lapsesTotal,
        lapsesSinceLeech,
        lastReviewUtc,
        nextReviewUtc,
        needsRecheck,
        lastEventId,
        updatedAtUtc,
      );
}

/// Immutable event model for `review_events` table rows.
class ReviewEvent {
  ReviewEvent({
    required this.eventId,
    required this.chunkId,
    this.taskId,
    this.sessionGroupId,
    required this.deviceId,
    required this.phase,
    required this.outcome,
    this.fsrsRating,
    this.confidenceLevel,
    this.elaborationTimeMs = 0,
    required this.paramSetId,
    required this.rawTimestampUtc,
    required this.timestampUtc,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) : metadata = Map<String, Object?>.unmodifiable(metadata);

  final String eventId;
  final String chunkId;
  final String? taskId;
  final String? sessionGroupId;
  final String deviceId;
  final String phase;
  final String outcome;
  final int? fsrsRating;
  final int? confidenceLevel;
  final int elaborationTimeMs;
  final String paramSetId;
  final int rawTimestampUtc;
  final int timestampUtc;
  final Map<String, Object?> metadata;

  ReviewEvent copyWith({
    String? eventId,
    String? chunkId,
    String? taskId,
    String? sessionGroupId,
    String? deviceId,
    String? phase,
    String? outcome,
    int? fsrsRating,
    bool clearFsrsRating = false,
    int? confidenceLevel,
    int? elaborationTimeMs,
    String? paramSetId,
    int? rawTimestampUtc,
    int? timestampUtc,
    Map<String, Object?>? metadata,
  }) {
    return ReviewEvent(
      eventId: eventId ?? this.eventId,
      chunkId: chunkId ?? this.chunkId,
      taskId: taskId ?? this.taskId,
      sessionGroupId: sessionGroupId ?? this.sessionGroupId,
      deviceId: deviceId ?? this.deviceId,
      phase: phase ?? this.phase,
      outcome: outcome ?? this.outcome,
      fsrsRating: clearFsrsRating ? null : (fsrsRating ?? this.fsrsRating),
      confidenceLevel: confidenceLevel ?? this.confidenceLevel,
      elaborationTimeMs: elaborationTimeMs ?? this.elaborationTimeMs,
      paramSetId: paramSetId ?? this.paramSetId,
      rawTimestampUtc: rawTimestampUtc ?? this.rawTimestampUtc,
      timestampUtc: timestampUtc ?? this.timestampUtc,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'event_id': eventId,
      'chunk_id': chunkId,
      'task_id': taskId,
      'session_group_id': sessionGroupId,
      'device_id': deviceId,
      'phase': phase,
      'outcome': outcome,
      'fsrs_rating': fsrsRating,
      'confidence_level': confidenceLevel,
      'elaboration_time_ms': elaborationTimeMs,
      'param_set_id': paramSetId,
      'raw_timestamp_utc': rawTimestampUtc,
      'timestamp_utc': timestampUtc,
      'metadata_json': jsonEncode(metadata),
    };
  }

  factory ReviewEvent.fromMap(Map<String, Object?> map) {
    final String metaRaw = (map['metadata_json'] as String?) ?? '{}';
    final Map<String, Object?> decodedMeta =
        (jsonDecode(metaRaw) as Map<Object?, Object?>).cast<String, Object?>();
    return ReviewEvent(
      eventId: map['event_id']! as String,
      chunkId: map['chunk_id']! as String,
      taskId: map['task_id'] as String?,
      sessionGroupId: map['session_group_id'] as String?,
      deviceId: map['device_id']! as String,
      phase: map['phase']! as String,
      outcome: map['outcome']! as String,
      fsrsRating: map['fsrs_rating'] as int?,
      confidenceLevel: map['confidence_level'] as int?,
      elaborationTimeMs: (map['elaboration_time_ms'] as int?) ?? 0,
      paramSetId: map['param_set_id']! as String,
      rawTimestampUtc: map['raw_timestamp_utc']! as int,
      timestampUtc: map['timestamp_utc']! as int,
      metadata: decodedMeta,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReviewEvent &&
        other.eventId == eventId &&
        other.chunkId == chunkId &&
        other.taskId == taskId &&
        other.sessionGroupId == sessionGroupId &&
        other.deviceId == deviceId &&
        other.phase == phase &&
        other.outcome == outcome &&
        other.fsrsRating == fsrsRating &&
        other.confidenceLevel == confidenceLevel &&
        other.elaborationTimeMs == elaborationTimeMs &&
        other.paramSetId == paramSetId &&
        other.rawTimestampUtc == rawTimestampUtc &&
        other.timestampUtc == timestampUtc &&
        _mapEquals(other.metadata, metadata);
  }

  @override
  int get hashCode => Object.hash(
        eventId,
        chunkId,
        taskId,
        sessionGroupId,
        deviceId,
        phase,
        outcome,
        fsrsRating,
        confidenceLevel,
        elaborationTimeMs,
        paramSetId,
        rawTimestampUtc,
        timestampUtc,
        // Unordered and from the values' own hashCode, because == compares
        // metadata regardless of key order and with the values' own ==.
        Object.hashAllUnordered(
          metadata.entries.map(
            (MapEntry<String, Object?> e) => Object.hash(e.key, e.value),
          ),
        ),
      );
}

/// Model for `mnemonic_card_state` table rows.
class MnemonicCardState {
  const MnemonicCardState({
    required this.chunkId,
    this.selectedConnectionWord = '',
    this.customConnectionMd = '',
    this.elaboratedStoryMd = '',
    this.sensoryTags = const <String>[],
    required this.deviceId,
    required this.updatedAtUtc,
  });

  final String chunkId;
  final String selectedConnectionWord;
  final String customConnectionMd;
  final String elaboratedStoryMd;
  final List<String> sensoryTags;
  final String deviceId;
  final int updatedAtUtc;

  MnemonicCardState copyWith({
    String? chunkId,
    String? selectedConnectionWord,
    String? customConnectionMd,
    String? elaboratedStoryMd,
    List<String>? sensoryTags,
    String? deviceId,
    int? updatedAtUtc,
  }) {
    return MnemonicCardState(
      chunkId: chunkId ?? this.chunkId,
      selectedConnectionWord:
          selectedConnectionWord ?? this.selectedConnectionWord,
      customConnectionMd: customConnectionMd ?? this.customConnectionMd,
      elaboratedStoryMd: elaboratedStoryMd ?? this.elaboratedStoryMd,
      sensoryTags: sensoryTags ?? this.sensoryTags,
      deviceId: deviceId ?? this.deviceId,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'chunk_id': chunkId,
      'selected_connection_word': selectedConnectionWord,
      'custom_connection_md': customConnectionMd,
      'elaborated_story_md': elaboratedStoryMd,
      'sensory_tags_json': jsonEncode(sensoryTags),
      'device_id': deviceId,
      'updated_at_utc': updatedAtUtc,
    };
  }

  factory MnemonicCardState.fromMap(Map<String, Object?> map) {
    final List<Object?> rawTags =
        jsonDecode((map['sensory_tags_json'] as String?) ?? '[]') as List<Object?>;
    return MnemonicCardState(
      chunkId: map['chunk_id']! as String,
      selectedConnectionWord: (map['selected_connection_word'] as String?) ?? '',
      customConnectionMd: (map['custom_connection_md'] as String?) ?? '',
      elaboratedStoryMd: (map['elaborated_story_md'] as String?) ?? '',
      sensoryTags: rawTags.map((Object? e) => e! as String).toList(),
      deviceId: map['device_id']! as String,
      updatedAtUtc: map['updated_at_utc']! as int,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MnemonicCardState &&
        other.chunkId == chunkId &&
        other.selectedConnectionWord == selectedConnectionWord &&
        other.customConnectionMd == customConnectionMd &&
        other.elaboratedStoryMd == elaboratedStoryMd &&
        _listEquals(other.sensoryTags, sensoryTags) &&
        other.deviceId == deviceId &&
        other.updatedAtUtc == updatedAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        chunkId,
        selectedConnectionWord,
        customConnectionMd,
        elaboratedStoryMd,
        Object.hashAll(sensoryTags),
        deviceId,
        updatedAtUtc,
      );
}

/// Model for `mnemonic_card_history` table rows.
class MnemonicCardHistory {
  const MnemonicCardHistory({
    required this.historyId,
    required this.chunkId,
    this.selectedConnectionWord = '',
    this.customConnectionMd = '',
    this.elaboratedStoryMd = '',
    this.sensoryTags = const <String>[],
    required this.deviceId,
    required this.updatedAtUtc,
    required this.archivedAtUtc,
    this.archiveReason = 'lww_conflict',
  });

  final String historyId;
  final String chunkId;
  final String selectedConnectionWord;
  final String customConnectionMd;
  final String elaboratedStoryMd;
  final List<String> sensoryTags;
  final String deviceId;
  final int updatedAtUtc;
  final int archivedAtUtc;
  final String archiveReason;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'history_id': historyId,
      'chunk_id': chunkId,
      'selected_connection_word': selectedConnectionWord,
      'custom_connection_md': customConnectionMd,
      'elaborated_story_md': elaboratedStoryMd,
      'sensory_tags_json': jsonEncode(sensoryTags),
      'device_id': deviceId,
      'updated_at_utc': updatedAtUtc,
      'archived_at_utc': archivedAtUtc,
      'archive_reason': archiveReason,
    };
  }

  factory MnemonicCardHistory.fromMap(Map<String, Object?> map) {
    final List<Object?> rawTags =
        jsonDecode((map['sensory_tags_json'] as String?) ?? '[]') as List<Object?>;
    return MnemonicCardHistory(
      historyId: map['history_id']! as String,
      chunkId: map['chunk_id']! as String,
      selectedConnectionWord: (map['selected_connection_word'] as String?) ?? '',
      customConnectionMd: (map['custom_connection_md'] as String?) ?? '',
      elaboratedStoryMd: (map['elaborated_story_md'] as String?) ?? '',
      sensoryTags: rawTags.map((Object? e) => e! as String).toList(),
      deviceId: map['device_id']! as String,
      updatedAtUtc: map['updated_at_utc']! as int,
      archivedAtUtc: map['archived_at_utc']! as int,
      archiveReason: (map['archive_reason'] as String?) ?? 'lww_conflict',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MnemonicCardHistory &&
        other.historyId == historyId &&
        other.chunkId == chunkId &&
        other.selectedConnectionWord == selectedConnectionWord &&
        other.customConnectionMd == customConnectionMd &&
        other.elaboratedStoryMd == elaboratedStoryMd &&
        _listEquals(other.sensoryTags, sensoryTags) &&
        other.deviceId == deviceId &&
        other.updatedAtUtc == updatedAtUtc &&
        other.archivedAtUtc == archivedAtUtc &&
        other.archiveReason == archiveReason;
  }

  @override
  int get hashCode => Object.hash(
        historyId,
        chunkId,
        selectedConnectionWord,
        customConnectionMd,
        elaboratedStoryMd,
        Object.hashAll(sensoryTags),
        deviceId,
        updatedAtUtc,
        archivedAtUtc,
        archiveReason,
      );
}

/// Model for `user_knowledge_profile` table rows.
class UserKnowledgeProfile {
  const UserKnowledgeProfile({
    required this.profileId,
    this.interests = const <String>[],
    this.knownLanguages = const <String>[],
    this.weeklyGoalDays = 5,
    this.weeklyFreezeAvailable = 1,
    this.dailyBudgetMinutes = 5,
    this.sensoryMode = 'active',
    this.targetRetention = 0.90,
    this.leechResearchOptIn = false,
    this.obsidianVaultPath,
    this.onboardingCompleted = false,
    required this.updatedAtUtc,
  });

  final String profileId;
  final List<String> interests;
  final List<String> knownLanguages;
  final int weeklyGoalDays;
  final int weeklyFreezeAvailable;
  final int dailyBudgetMinutes;
  final String sensoryMode;
  final double targetRetention;
  final bool leechResearchOptIn;
  final String? obsidianVaultPath;
  final bool onboardingCompleted;
  final int updatedAtUtc;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'profile_id': profileId,
      'interests_json': jsonEncode(interests),
      'known_languages_json': jsonEncode(knownLanguages),
      'weekly_goal_days': weeklyGoalDays,
      'weekly_freeze_available': weeklyFreezeAvailable,
      'daily_budget_minutes': dailyBudgetMinutes,
      'sensory_mode': sensoryMode,
      'target_retention': targetRetention,
      'leech_research_opt_in': leechResearchOptIn ? 1 : 0,
      'obsidian_vault_path': obsidianVaultPath,
      'onboarding_completed': onboardingCompleted ? 1 : 0,
      'updated_at_utc': updatedAtUtc,
    };
  }

  factory UserKnowledgeProfile.fromMap(Map<String, Object?> map) {
    final List<Object?> rawInterests =
        jsonDecode((map['interests_json'] as String?) ?? '[]') as List<Object?>;
    final List<Object?> rawLanguages =
        jsonDecode((map['known_languages_json'] as String?) ?? '[]')
            as List<Object?>;
    return UserKnowledgeProfile(
      profileId: map['profile_id']! as String,
      interests: rawInterests.map((Object? e) => e! as String).toList(),
      knownLanguages: rawLanguages.map((Object? e) => e! as String).toList(),
      weeklyGoalDays: (map['weekly_goal_days'] as int?) ?? 5,
      weeklyFreezeAvailable: (map['weekly_freeze_available'] as int?) ?? 1,
      dailyBudgetMinutes: (map['daily_budget_minutes'] as int?) ?? 5,
      sensoryMode: (map['sensory_mode'] as String?) ?? 'active',
      targetRetention: ((map['target_retention'] as num?) ?? 0.90).toDouble(),
      leechResearchOptIn: ((map['leech_research_opt_in'] as int?) ?? 0) == 1,
      obsidianVaultPath: map['obsidian_vault_path'] as String?,
      onboardingCompleted: ((map['onboarding_completed'] as int?) ?? 0) == 1,
      updatedAtUtc: map['updated_at_utc']! as int,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserKnowledgeProfile &&
        other.profileId == profileId &&
        _listEquals(other.interests, interests) &&
        _listEquals(other.knownLanguages, knownLanguages) &&
        other.weeklyGoalDays == weeklyGoalDays &&
        other.weeklyFreezeAvailable == weeklyFreezeAvailable &&
        other.dailyBudgetMinutes == dailyBudgetMinutes &&
        other.sensoryMode == sensoryMode &&
        other.targetRetention == targetRetention &&
        other.leechResearchOptIn == leechResearchOptIn &&
        other.obsidianVaultPath == obsidianVaultPath &&
        other.onboardingCompleted == onboardingCompleted &&
        other.updatedAtUtc == updatedAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        profileId,
        Object.hashAll(interests),
        Object.hashAll(knownLanguages),
        weeklyGoalDays,
        weeklyFreezeAvailable,
        dailyBudgetMinutes,
        sensoryMode,
        targetRetention,
        leechResearchOptIn,
        obsidianVaultPath,
        onboardingCompleted,
        updatedAtUtc,
      );
}

/// Model for `study_news_items` table rows.
class StudyNewsItem {
  const StudyNewsItem({
    required this.newsId,
    required this.category,
    required this.topicTag,
    required this.title,
    required this.summaryMd,
    required this.practiceTakeawayMd,
    required this.evidenceLevel,
    required this.peerReviewed,
    required this.citation,
    required this.sourceUrl,
    required this.publishedAtUtc,
  });

  final String newsId;
  final String category;
  final String topicTag;
  final String title;
  final String summaryMd;
  final String practiceTakeawayMd;
  final String evidenceLevel;
  final bool peerReviewed;
  final String citation;
  final String sourceUrl;
  final int publishedAtUtc;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'news_id': newsId,
      'category': category,
      'topic_tag': topicTag,
      'title': title,
      'summary_md': summaryMd,
      'practice_takeaway_md': practiceTakeawayMd,
      'evidence_level': evidenceLevel,
      'peer_reviewed': peerReviewed ? 1 : 0,
      'citation': citation,
      'source_url': sourceUrl,
      'published_at_utc': publishedAtUtc,
    };
  }

  factory StudyNewsItem.fromMap(Map<String, Object?> map) {
    return StudyNewsItem(
      newsId: map['news_id']! as String,
      category: map['category']! as String,
      topicTag: map['topic_tag']! as String,
      title: map['title']! as String,
      summaryMd: map['summary_md']! as String,
      practiceTakeawayMd: map['practice_takeaway_md']! as String,
      evidenceLevel: map['evidence_level']! as String,
      peerReviewed: (map['peer_reviewed']! as int) == 1,
      citation: map['citation']! as String,
      sourceUrl: map['source_url']! as String,
      publishedAtUtc: map['published_at_utc']! as int,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StudyNewsItem &&
        other.newsId == newsId &&
        other.category == category &&
        other.topicTag == topicTag &&
        other.title == title &&
        other.summaryMd == summaryMd &&
        other.practiceTakeawayMd == practiceTakeawayMd &&
        other.evidenceLevel == evidenceLevel &&
        other.peerReviewed == peerReviewed &&
        other.citation == citation &&
        other.sourceUrl == sourceUrl &&
        other.publishedAtUtc == publishedAtUtc;
  }

  @override
  int get hashCode => Object.hash(
        newsId,
        category,
        topicTag,
        title,
        summaryMd,
        practiceTakeawayMd,
        evidenceLevel,
        peerReviewed,
        citation,
        sourceUrl,
        publishedAtUtc,
      );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final MapEntry<String, Object?> entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
