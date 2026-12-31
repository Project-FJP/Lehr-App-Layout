import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:uuid/uuid.dart';

/// Result of merging two versions of a `mnemonic_card_state` row.
class MnemonicMergeResult {
  const MnemonicMergeResult({
    required this.winner,
    required this.archivedLoser,
  });

  final MnemonicCardState winner;
  final MnemonicCardHistory? archivedLoser;
}

/// Result of merging a batch of conflicting `mnemonic_card_state` versions.
class MnemonicMergeBatchResult {
  MnemonicMergeBatchResult({
    required this.winner,
    required List<MnemonicCardHistory> archivedHistory,
  }) : archivedHistory = List<MnemonicCardHistory>.unmodifiable(archivedHistory);

  final MnemonicCardState winner;
  final List<MnemonicCardHistory> archivedHistory;
}

/// Deterministic Last-Write-Wins merger for `mnemonic_card_state`.
///
/// Orders conflicts by `(updatedAtUtc DESC, deviceId DESC)` and archives every
/// losing version losslessly into `mnemonic_card_history`.
class MnemonicMerger {
  MnemonicMerger({
    String Function()? generateHistoryId,
  }) : _generateHistoryId = generateHistoryId ?? _defaultHistoryId;

  static const String conflictArchiveReason = 'lww_conflict';
  static const Uuid _uuid = Uuid();

  final String Function() _generateHistoryId;

  /// Merges [incoming] against [current] without losing conflicting revisions.
  MnemonicMergeResult mergePair({
    required MnemonicCardState? current,
    required MnemonicCardState incoming,
    required int archivedAtUtc,
  }) {
    if (current == null) {
      return MnemonicMergeResult(winner: incoming, archivedLoser: null);
    }
    if (current.chunkId != incoming.chunkId) {
      throw ArgumentError(
        'Cannot merge mnemonic states for different chunks: '
        '${current.chunkId} vs ${incoming.chunkId}.',
      );
    }
    if (current == incoming) {
      return MnemonicMergeResult(winner: current, archivedLoser: null);
    }

    final int comparison = _compareLww(current, incoming);
    final MnemonicCardState winner = comparison >= 0 ? current : incoming;
    final MnemonicCardState loser = comparison >= 0 ? incoming : current;

    final MnemonicCardHistory history = MnemonicCardHistory(
      historyId: _generateHistoryId(),
      chunkId: loser.chunkId,
      selectedConnectionWord: loser.selectedConnectionWord,
      customConnectionMd: loser.customConnectionMd,
      elaboratedStoryMd: loser.elaboratedStoryMd,
      sensoryTags: List<String>.unmodifiable(loser.sensoryTags),
      deviceId: loser.deviceId,
      updatedAtUtc: loser.updatedAtUtc,
      archivedAtUtc: archivedAtUtc,
      archiveReason: conflictArchiveReason,
    );

    return MnemonicMergeResult(winner: winner, archivedLoser: history);
  }

  /// Merges a non-empty list of candidates deterministically via LWW.
  MnemonicMergeBatchResult mergeAll({
    required List<MnemonicCardState> candidates,
    required int archivedAtUtc,
  }) {
    if (candidates.isEmpty) {
      throw ArgumentError('candidates must not be empty.');
    }

    MnemonicCardState winner = candidates.first;
    final List<MnemonicCardHistory> archived = <MnemonicCardHistory>[];

    for (int i = 1; i < candidates.length; i++) {
      final MnemonicMergeResult merged = mergePair(
        current: winner,
        incoming: candidates[i],
        archivedAtUtc: archivedAtUtc,
      );
      winner = merged.winner;
      if (merged.archivedLoser != null) {
        archived.add(merged.archivedLoser!);
      }
    }

    return MnemonicMergeBatchResult(
      winner: winner,
      archivedHistory: archived,
    );
  }

  /// Positive if [a] wins over [b], negative if [b] wins over [a].
  static int _compareLww(MnemonicCardState a, MnemonicCardState b) {
    final int tsCmp = a.updatedAtUtc.compareTo(b.updatedAtUtc);
    if (tsCmp != 0) return tsCmp;
    return a.deviceId.compareTo(b.deviceId);
  }

  static String _defaultHistoryId() => _uuid.v7();
}
