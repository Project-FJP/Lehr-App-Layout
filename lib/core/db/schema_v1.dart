import 'package:sqlite3/common.dart';

/// SQLCipher / SQLite schema version 1 matching SPEC_V4.md Teil 1.2 exactly.
abstract final class SchemaV1 {
  static const int version = 1;

  static const List<String> allTableNames = <String>[
    'domains',
    'modules',
    'concept_nodes',
    'concept_prerequisites',
    'micro_chunks',
    'task_variants',
    'user_knowledge_profile',
    'fsrs_parameter_sets',
    'mnemonic_card_state',
    'mnemonic_card_history',
    'user_progress_state',
    'review_events',
    'study_news_items',
  ];

  static const List<String> allIndexNames = <String>[
    'idx_user_progress_due',
    'idx_review_events_chunk_canonical',
    'idx_study_news_category_evidence',
  ];

  static const String createDomains = '''
CREATE TABLE IF NOT EXISTS domains (
  domain_id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  language_code TEXT NOT NULL,
  version TEXT NOT NULL,
  created_at_utc INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createModules = '''
CREATE TABLE IF NOT EXISTS modules (
  module_id TEXT PRIMARY KEY,
  domain_id TEXT NOT NULL REFERENCES domains(domain_id) ON DELETE RESTRICT,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createConceptNodes = '''
CREATE TABLE IF NOT EXISTS concept_nodes (
  concept_id TEXT PRIMARY KEY,
  module_id TEXT NOT NULL REFERENCES modules(module_id) ON DELETE RESTRICT,
  title TEXT NOT NULL,
  summary_md TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createConceptPrerequisites = '''
CREATE TABLE IF NOT EXISTS concept_prerequisites (
  concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
  prerequisite_concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
  PRIMARY KEY (concept_id, prerequisite_concept_id),
  CHECK (concept_id <> prerequisite_concept_id)
);''';

  static const String createMicroChunks = '''
CREATE TABLE IF NOT EXISTS micro_chunks (
  chunk_id TEXT PRIMARY KEY,
  concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
  module_id TEXT NOT NULL REFERENCES modules(module_id) ON DELETE RESTRICT,
  title TEXT NOT NULL,
  explanation_md TEXT NOT NULL,
  context_md TEXT NOT NULL,
  example_connections_json TEXT NOT NULL,
  sensory_cues_json TEXT NOT NULL,
  strict_minimal_pairs_json TEXT NOT NULL DEFAULT '[]',
  memory_pairs_json TEXT NOT NULL DEFAULT '[]',
  media_assets_json TEXT NOT NULL DEFAULT '[]',
  content_version TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
  source_path TEXT,
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createTaskVariants = '''
CREATE TABLE IF NOT EXISTS task_variants (
  task_id TEXT PRIMARY KEY,
  chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
  game_type TEXT NOT NULL CHECK (game_type IN (
    'connection_smith',
    'cloze_builder',
    'deep_match_memory',
    'concept_sorter',
    'sequence_builder',
    'error_detective',
    'labeling_game',
    'reverse_recall',
    'mini_feynman'
  )),
  phase TEXT NOT NULL CHECK (phase IN ('comprehension', 'srs_recall', 'leech_rehab', 'calibration')),
  estimated_seconds INTEGER NOT NULL CHECK (estimated_seconds > 0),
  payload_json TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createUserKnowledgeProfile = '''
CREATE TABLE IF NOT EXISTS user_knowledge_profile (
  profile_id TEXT PRIMARY KEY,
  interests_json TEXT NOT NULL DEFAULT '[]',
  known_languages_json TEXT NOT NULL DEFAULT '[]',
  weekly_goal_days INTEGER NOT NULL DEFAULT 5 CHECK (weekly_goal_days BETWEEN 1 AND 7),
  weekly_freeze_available INTEGER NOT NULL DEFAULT 1 CHECK (weekly_freeze_available BETWEEN 0 AND 2),
  daily_budget_minutes INTEGER NOT NULL DEFAULT 5 CHECK (daily_budget_minutes IN (2, 5, 10)),
  sensory_mode TEXT NOT NULL DEFAULT 'active' CHECK (sensory_mode IN ('active', 'commute')),
  target_retention REAL NOT NULL DEFAULT 0.90 CHECK (target_retention >= 0.80 AND target_retention <= 0.95),
  leech_research_opt_in INTEGER NOT NULL DEFAULT 0 CHECK (leech_research_opt_in IN (0, 1)),
  obsidian_vault_path TEXT,
  onboarding_completed INTEGER NOT NULL DEFAULT 0 CHECK (onboarding_completed IN (0, 1)),
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createFsrsParameterSets = '''
CREATE TABLE IF NOT EXISTS fsrs_parameter_sets (
  param_set_id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  weights_json TEXT NOT NULL,
  is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
  created_at_utc INTEGER NOT NULL
);''';

  static const String createMnemonicCardState = '''
CREATE TABLE IF NOT EXISTS mnemonic_card_state (
  chunk_id TEXT PRIMARY KEY REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
  selected_connection_word TEXT NOT NULL DEFAULT '',
  custom_connection_md TEXT NOT NULL DEFAULT '',
  elaborated_story_md TEXT NOT NULL DEFAULT '',
  sensory_tags_json TEXT NOT NULL DEFAULT '[]',
  device_id TEXT NOT NULL,
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createMnemonicCardHistory = '''
CREATE TABLE IF NOT EXISTS mnemonic_card_history (
  history_id TEXT PRIMARY KEY,
  chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
  selected_connection_word TEXT NOT NULL DEFAULT '',
  custom_connection_md TEXT NOT NULL DEFAULT '',
  elaborated_story_md TEXT NOT NULL DEFAULT '',
  sensory_tags_json TEXT NOT NULL DEFAULT '[]',
  device_id TEXT NOT NULL,
  updated_at_utc INTEGER NOT NULL,
  archived_at_utc INTEGER NOT NULL,
  archive_reason TEXT NOT NULL DEFAULT 'lww_conflict'
);''';

  static const String createUserProgressState = '''
CREATE TABLE IF NOT EXISTS user_progress_state (
  chunk_id TEXT PRIMARY KEY REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
  param_set_id TEXT NOT NULL REFERENCES fsrs_parameter_sets(param_set_id) ON DELETE RESTRICT,
  lifecycle_state TEXT NOT NULL DEFAULT 'LOCKED' CHECK (
    lifecycle_state IN ('LOCKED', 'INTRODUCED', 'IN_SRS', 'MASTERED', 'LEECH_PAUSED', 'ARCHIVED')
  ),
  learning_step_index INTEGER NOT NULL DEFAULT 0,
  fsrs_stability REAL NOT NULL DEFAULT 0.0,
  fsrs_difficulty REAL NOT NULL DEFAULT 5.0,
  reps INTEGER NOT NULL DEFAULT 0,
  lapses_total INTEGER NOT NULL DEFAULT 0,
  lapses_since_leech INTEGER NOT NULL DEFAULT 0,
  last_review_utc INTEGER,
  next_review_utc INTEGER,
  needs_recheck INTEGER NOT NULL DEFAULT 0 CHECK (needs_recheck IN (0, 1)),
  last_event_id TEXT,
  updated_at_utc INTEGER NOT NULL
);''';

  static const String createReviewEvents = '''
CREATE TABLE IF NOT EXISTS review_events (
  event_id TEXT PRIMARY KEY,
  chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
  task_id TEXT,
  session_group_id TEXT,
  device_id TEXT NOT NULL,
  phase TEXT NOT NULL CHECK (phase IN ('comprehension', 'srs_recall', 'leech_rehab', 'calibration')),
  outcome TEXT NOT NULL CHECK (outcome IN ('passed', 'failed', 'skipped')),
  fsrs_rating INTEGER CHECK (fsrs_rating IS NULL OR fsrs_rating BETWEEN 1 AND 4),
  confidence_level INTEGER CHECK (confidence_level IS NULL OR confidence_level BETWEEN 1 AND 3),
  elaboration_time_ms INTEGER NOT NULL DEFAULT 0 CHECK (elaboration_time_ms >= 0),
  param_set_id TEXT NOT NULL REFERENCES fsrs_parameter_sets(param_set_id) ON DELETE RESTRICT,
  raw_timestamp_utc INTEGER NOT NULL,
  timestamp_utc INTEGER NOT NULL,
  metadata_json TEXT NOT NULL DEFAULT '{}'
);''';

  static const String createStudyNewsItems = '''
CREATE TABLE IF NOT EXISTS study_news_items (
  news_id TEXT PRIMARY KEY,
  category TEXT NOT NULL CHECK (category IN ('practice_tip', 'research')),
  topic_tag TEXT NOT NULL,
  title TEXT NOT NULL,
  summary_md TEXT NOT NULL,
  practice_takeaway_md TEXT NOT NULL,
  evidence_level TEXT NOT NULL CHECK (
    evidence_level IN ('practice_guideline', 'human_rct', 'meta_analysis', 'observational', 'animal_preclinical')
  ),
  peer_reviewed INTEGER NOT NULL DEFAULT 0 CHECK (peer_reviewed IN (0, 1)),
  citation TEXT NOT NULL,
  source_url TEXT NOT NULL,
  published_at_utc INTEGER NOT NULL,
  CHECK (category <> 'research' OR (peer_reviewed = 1 AND evidence_level <> 'practice_guideline'))
);''';

  static const String createIndexUserProgressDue = '''
CREATE INDEX IF NOT EXISTS idx_user_progress_due
  ON user_progress_state(lifecycle_state, next_review_utc);''';

  static const String createIndexReviewEventsChunkCanonical = '''
CREATE INDEX IF NOT EXISTS idx_review_events_chunk_canonical
  ON review_events(chunk_id, timestamp_utc, device_id, event_id);''';

  static const String createIndexStudyNewsCategoryEvidence = '''
CREATE INDEX IF NOT EXISTS idx_study_news_category_evidence
  ON study_news_items(category, evidence_level, published_at_utc);''';

  static const List<String> tableStatements = <String>[
    createDomains,
    createModules,
    createConceptNodes,
    createConceptPrerequisites,
    createMicroChunks,
    createTaskVariants,
    createUserKnowledgeProfile,
    createFsrsParameterSets,
    createMnemonicCardState,
    createMnemonicCardHistory,
    createUserProgressState,
    createReviewEvents,
    createStudyNewsItems,
  ];

  static const List<String> indexStatements = <String>[
    createIndexUserProgressDue,
    createIndexReviewEventsChunkCanonical,
    createIndexStudyNewsCategoryEvidence,
  ];

  /// Creates all 13 tables and 3 indexes idempotently and sets `user_version`.
  static void apply(CommonDatabase db) {
    for (final String statement in tableStatements) {
      db.execute(statement);
    }
    for (final String statement in indexStatements) {
      db.execute(statement);
    }
    db.execute('PRAGMA user_version = $version;');
  }
}
