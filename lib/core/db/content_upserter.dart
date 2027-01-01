import 'package:lernapp/core/db/app_database.dart';
import 'package:sqlite3/common.dart';

/// Strict semantic version (`MAJOR.MINOR.PATCH`).
class SemVer implements Comparable<SemVer> {
  const SemVer(this.major, this.minor, this.patch);

  static final RegExp _pattern = RegExp(r'^(\d+)\.(\d+)\.(\d+)$');

  final int major;
  final int minor;
  final int patch;

  factory SemVer.parse(String raw) {
    final Match? match = _pattern.firstMatch(raw.trim());
    if (match == null) {
      throw FormatException('Invalid SemVer string (expected MAJOR.MINOR.PATCH): $raw');
    }
    return SemVer(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  @override
  int compareTo(SemVer other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator <(SemVer other) => compareTo(other) < 0;
  bool operator >(SemVer other) => compareTo(other) > 0;
  bool operator <=(SemVer other) => compareTo(other) <= 0;
  bool operator >=(SemVer other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SemVer &&
        other.major == major &&
        other.minor == minor &&
        other.patch == patch;
  }

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// Persistent row model for the `micro_chunks` table.
class MicroChunkRecord {
  const MicroChunkRecord({
    required this.chunkId,
    required this.conceptId,
    required this.moduleId,
    required this.title,
    required this.explanationMd,
    required this.contextMd,
    required this.exampleConnectionsJson,
    required this.sensoryCuesJson,
    required this.contentVersion,
    required this.contentHash,
    required this.updatedAtUtc,
    this.strictMinimalPairsJson = '[]',
    this.memoryPairsJson = '[]',
    this.mediaAssetsJson = '[]',
    this.status = 'active',
    this.sourcePath,
  });

  final String chunkId;
  final String conceptId;
  final String moduleId;
  final String title;
  final String explanationMd;
  final String contextMd;
  final String exampleConnectionsJson;
  final String sensoryCuesJson;
  final String strictMinimalPairsJson;
  final String memoryPairsJson;
  final String mediaAssetsJson;
  final String contentVersion;
  final String contentHash;
  final String status;
  final String? sourcePath;
  final int updatedAtUtc;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'chunk_id': chunkId,
      'concept_id': conceptId,
      'module_id': moduleId,
      'title': title,
      'explanation_md': explanationMd,
      'context_md': contextMd,
      'example_connections_json': exampleConnectionsJson,
      'sensory_cues_json': sensoryCuesJson,
      'strict_minimal_pairs_json': strictMinimalPairsJson,
      'memory_pairs_json': memoryPairsJson,
      'media_assets_json': mediaAssetsJson,
      'content_version': contentVersion,
      'content_hash': contentHash,
      'status': status,
      'source_path': sourcePath,
      'updated_at_utc': updatedAtUtc,
    };
  }

  factory MicroChunkRecord.fromMap(Map<String, Object?> map) {
    return MicroChunkRecord(
      chunkId: map['chunk_id']! as String,
      conceptId: map['concept_id']! as String,
      moduleId: map['module_id']! as String,
      title: map['title']! as String,
      explanationMd: map['explanation_md']! as String,
      contextMd: map['context_md']! as String,
      exampleConnectionsJson: map['example_connections_json']! as String,
      sensoryCuesJson: map['sensory_cues_json']! as String,
      strictMinimalPairsJson:
          (map['strict_minimal_pairs_json'] as String?) ?? '[]',
      memoryPairsJson: (map['memory_pairs_json'] as String?) ?? '[]',
      mediaAssetsJson: (map['media_assets_json'] as String?) ?? '[]',
      contentVersion: map['content_version']! as String,
      contentHash: map['content_hash']! as String,
      status: (map['status'] as String?) ?? 'active',
      sourcePath: map['source_path'] as String?,
      updatedAtUtc: map['updated_at_utc']! as int,
    );
  }
}

/// Outcome of upserting a single [MicroChunkRecord].
enum ContentUpsertOutcome {
  inserted,
  updatedMinorOrPatch,
  updatedMajorRecheck,
}

/// Aggregated result of synchronizing a complete module snapshot.
class ContentUpsertReport {
  const ContentUpsertReport({
    required this.insertedCount,
    required this.updatedMinorOrPatchCount,
    required this.updatedMajorRecheckCount,
    required this.archivedCount,
    required this.recheckChunkIds,
    required this.archivedChunkIds,
  });

  final int insertedCount;
  final int updatedMinorOrPatchCount;
  final int updatedMajorRecheckCount;
  final int archivedCount;
  final List<String> recheckChunkIds;
  final List<String> archivedChunkIds;
}

/// No-cascade SemVer-aware content upserter.
///
/// Always uses `INSERT ... ON CONFLICT(chunk_id) DO UPDATE` and never deletes
/// chunks or user progress.
class ContentUpserter {
  const ContentUpserter(this._db);

  final AppDatabase _db;

  static const String _upsertSql = '''
INSERT INTO micro_chunks (
  chunk_id,
  concept_id,
  module_id,
  title,
  explanation_md,
  context_md,
  example_connections_json,
  sensory_cues_json,
  strict_minimal_pairs_json,
  memory_pairs_json,
  media_assets_json,
  content_version,
  content_hash,
  status,
  source_path,
  updated_at_utc
) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
ON CONFLICT(chunk_id) DO UPDATE SET
  concept_id = excluded.concept_id,
  module_id = excluded.module_id,
  title = excluded.title,
  explanation_md = excluded.explanation_md,
  context_md = excluded.context_md,
  example_connections_json = excluded.example_connections_json,
  sensory_cues_json = excluded.sensory_cues_json,
  strict_minimal_pairs_json = excluded.strict_minimal_pairs_json,
  memory_pairs_json = excluded.memory_pairs_json,
  media_assets_json = excluded.media_assets_json,
  content_version = excluded.content_version,
  content_hash = excluded.content_hash,
  status = excluded.status,
  source_path = excluded.source_path,
  updated_at_utc = excluded.updated_at_utc;
''';

  /// Upserts a single [MicroChunkRecord] according to SPEC_V4.md Teil 1.3.
  ContentUpsertOutcome upsertChunk(MicroChunkRecord chunk) {
    final SemVer incomingVersion = SemVer.parse(chunk.contentVersion);
    final ResultSet existingRows = _db.select(
      'SELECT content_version FROM micro_chunks WHERE chunk_id = ?;',
      <Object?>[chunk.chunkId],
    );

    if (existingRows.isEmpty) {
      _executeUpsert(chunk);
      return ContentUpsertOutcome.inserted;
    }

    final SemVer existingVersion =
        SemVer.parse(existingRows.single['content_version']! as String);
    if (incomingVersion < existingVersion) {
      throw ArgumentError(
        'Content version downgrade rejected for ${chunk.chunkId}: '
        '$existingVersion -> $incomingVersion',
      );
    }

    _executeUpsert(chunk);

    if (chunk.status == 'archived') {
      _db.execute(
        '''
        UPDATE user_progress_state
        SET lifecycle_state = 'ARCHIVED', updated_at_utc = MAX(updated_at_utc, ?)
        WHERE chunk_id = ? AND lifecycle_state <> 'ARCHIVED';
        ''',
        <Object?>[chunk.updatedAtUtc, chunk.chunkId],
      );
    } else if (chunk.status == 'active') {
      _db.execute(
        '''
        UPDATE user_progress_state
        SET lifecycle_state = CASE
              WHEN lapses_since_leech >= 4 THEN 'LEECH_PAUSED'
              WHEN last_review_utc IS NULL THEN 'LOCKED'
              ELSE 'IN_SRS'
            END,
            updated_at_utc = MAX(updated_at_utc, ?)
        WHERE chunk_id = ? AND lifecycle_state = 'ARCHIVED';
        ''',
        <Object?>[chunk.updatedAtUtc, chunk.chunkId],
      );
    }

    if (incomingVersion.major > existingVersion.major) {
      _db.execute(
        '''
        UPDATE user_progress_state
        SET needs_recheck = 1, updated_at_utc = MAX(updated_at_utc, ?)
        WHERE chunk_id = ?;
        ''',
        <Object?>[chunk.updatedAtUtc, chunk.chunkId],
      );
      return ContentUpsertOutcome.updatedMajorRecheck;
    }

    return ContentUpsertOutcome.updatedMinorOrPatch;
  }

  /// Synchronizes a full module snapshot atomically and archives missing chunks.
  ContentUpsertReport syncModuleSnapshot({
    required String moduleId,
    required List<MicroChunkRecord> incomingChunks,
    required int updatedAtUtc,
  }) {
    return _db.runInTransaction<ContentUpsertReport>(() {
      int insertedCount = 0;
      int updatedMinorOrPatchCount = 0;
      int updatedMajorRecheckCount = 0;
      final List<String> recheckChunkIds = <String>[];
      final Set<String> incomingIds = <String>{};

      for (final MicroChunkRecord chunk in incomingChunks) {
        if (chunk.moduleId != moduleId) {
          throw ArgumentError(
            'Chunk ${chunk.chunkId} belongs to module ${chunk.moduleId}, '
            'expected $moduleId.',
          );
        }
        incomingIds.add(chunk.chunkId);
        final ContentUpsertOutcome outcome = upsertChunk(chunk);
        switch (outcome) {
          case ContentUpsertOutcome.inserted:
            insertedCount++;
          case ContentUpsertOutcome.updatedMinorOrPatch:
            updatedMinorOrPatchCount++;
          case ContentUpsertOutcome.updatedMajorRecheck:
            updatedMajorRecheckCount++;
            recheckChunkIds.add(chunk.chunkId);
        }
      }

      final ResultSet activeRows = _db.select(
        '''
        SELECT chunk_id FROM micro_chunks
        WHERE module_id = ? AND status <> 'archived'
        ORDER BY chunk_id ASC;
        ''',
        <Object?>[moduleId],
      );

      final List<String> archivedChunkIds = <String>[];
      for (final Row row in activeRows) {
        final String chunkId = row['chunk_id']! as String;
        if (!incomingIds.contains(chunkId)) {
          _db.execute(
            '''
            UPDATE micro_chunks
            SET status = 'archived', updated_at_utc = ?
            WHERE chunk_id = ?;
            ''',
            <Object?>[updatedAtUtc, chunkId],
          );
          _db.execute(
            '''
            UPDATE user_progress_state
            SET lifecycle_state = 'ARCHIVED', updated_at_utc = MAX(updated_at_utc, ?)
            WHERE chunk_id = ?;
            ''',
            <Object?>[updatedAtUtc, chunkId],
          );
          archivedChunkIds.add(chunkId);
        }
      }

      return ContentUpsertReport(
        insertedCount: insertedCount,
        updatedMinorOrPatchCount: updatedMinorOrPatchCount,
        updatedMajorRecheckCount: updatedMajorRecheckCount,
        archivedCount: archivedChunkIds.length,
        recheckChunkIds: recheckChunkIds,
        archivedChunkIds: archivedChunkIds,
      );
    });
  }

  void _executeUpsert(MicroChunkRecord chunk) {
    _db.execute(
      _upsertSql,
      <Object?>[
        chunk.chunkId,
        chunk.conceptId,
        chunk.moduleId,
        chunk.title,
        chunk.explanationMd,
        chunk.contextMd,
        chunk.exampleConnectionsJson,
        chunk.sensoryCuesJson,
        chunk.strictMinimalPairsJson,
        chunk.memoryPairsJson,
        chunk.mediaAssetsJson,
        chunk.contentVersion,
        chunk.contentHash,
        chunk.status,
        chunk.sourcePath,
        chunk.updatedAtUtc,
      ],
    );
  }
}
