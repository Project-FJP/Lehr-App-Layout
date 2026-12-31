import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';

/// Deterministic, clock-free event-sourcing replay engine.
///
/// Strictly forbids reading the wall clock; every calculation uses integer
/// Unix-Epoch seconds (UTC) embedded inside [ReviewEvent]s. The writing device
/// fixes `timestampUtc` once at event creation via [resolveDeviceEventTimestamp];
/// importers preserve both `timestampUtc` and `rawTimestampUtc` unchanged via
/// [importSegmentEvents].
class EventReplayEngine {
  const EventReplayEngine({
    ReviewEventApplier applier = const ReviewEventApplier(),
  }) : _applier = applier;

  final ReviewEventApplier _applier;

  /// Fixes `timestampUtc` exactly once on the writing device before storage or sync.
  ///
  /// Returns `rawTimestampUtc` for the device's first event
  /// ([prevDeviceTimestampUtc] is `null`), otherwise
  /// `max(rawTimestampUtc, prevDeviceTimestampUtc + 1)`.
  static int resolveDeviceEventTimestamp({
    required int rawTimestampUtc,
    int? prevDeviceTimestampUtc,
  }) {
    if (prevDeviceTimestampUtc == null) {
      return rawTimestampUtc;
    }
    return math.max(rawTimestampUtc, prevDeviceTimestampUtc + 1);
  }

  /// Accepts incoming segment events verbatim without mutating timestamps.
  ///
  /// Events whose `eventId` is already present in [existingEventIds] or
  /// appeared earlier in [incomingEvents] are ignored so existing entries are
  /// never overwritten.
  static List<ReviewEvent> importSegmentEvents({
    required List<ReviewEvent> incomingEvents,
    Set<String> existingEventIds = const <String>{},
  }) {
    final Set<String> seen = Set<String>.from(existingEventIds);
    final List<ReviewEvent> accepted = <ReviewEvent>[];
    for (final ReviewEvent event in incomingEvents) {
      if (seen.add(event.eventId)) {
        accepted.add(event);
      }
    }
    return accepted;
  }

  /// Deduplicates [events] by `eventId`, sorts canonically by
  /// `(timestampUtc ASC, deviceId ASC, eventId ASC)`, and replays them onto
  /// [initialState] (or a fresh initial state).
  ///
  /// Without [initialState] this computes only the event-driven part of the
  /// state: `ARCHIVED` and `needsRecheck` come from content updates and are
  /// not restored. For a stored learning state use [replayFullChunk].
  UserProgressState replayChunk(
    List<ReviewEvent> events,
    Map<String, FsrsParameterSet> paramSetMap,
    double targetRetention, {
    UserProgressState? initialState,
  }) {
    if (events.isEmpty) {
      if (initialState != null) {
        return initialState;
      }
      throw ArgumentError(
        'Cannot replay an empty event list without an initialState.',
      );
    }

    final List<ReviewEvent> canonical = _canonicalOrder(events);
    final String expectedChunkId = initialState?.chunkId ?? canonical.first.chunkId;
    _requireSingleChunk(canonical, expectedChunkId);

    if (initialState != null) {
      final int? watermarkUtc = initialState.lastReviewUtc != null &&
              initialState.lastEventId != null
          ? math.max(initialState.lastReviewUtc!, initialState.updatedAtUtc)
          : (initialState.lastReviewUtc ??
              (initialState.lastEventId != null
                  ? initialState.updatedAtUtc
                  : null));
      if (watermarkUtc != null && canonical.first.timestampUtc <= watermarkUtc) {
        throw ArgumentError(
          'Cannot incrementally replay event ${canonical.first.eventId} '
          '(timestampUtc: ${canonical.first.timestampUtc}) onto initialState '
          'with watermark $watermarkUtc; perform a full replay from all chunk events.',
        );
      }
    }

    final UserProgressState state = initialState ??
        UserProgressState.initial(
          chunkId: expectedChunkId,
          paramSetId: canonical.first.paramSetId,
          updatedAtUtc: canonical.first.timestampUtc,
        );

    return _applyAll(state, canonical, paramSetMap, targetRetention);
  }

  /// Full replay of all [events] of one chunk for its stored learning state
  /// (SPEC_V4.md Teil 1.3, Kanonisches Replay, Punkt 4).
  ///
  /// FSRS values, counters and due dates come from the events only. Two fields
  /// also depend on content:
  /// - `ARCHIVED` follows [chunkStatus] (`micro_chunks.status`): `archived`
  ///   yields `ARCHIVED`, `active` the event state, `draft` keeps a stored
  ///   `ARCHIVED` and otherwise the event state.
  /// - A stored `needsRecheck` is put back into the event flow before the first
  ///   event newer than `storedState.updatedAtUtc` (or at the end), so only
  ///   [ReviewEventApplier] decides whether a later event clears it.
  ///
  /// `updatedAtUtc` is the maximum of the stored and the replayed value.
  /// [storedState] is `null` if no learning state exists yet. Throws
  /// [ArgumentError] for an empty event list, an unknown [chunkStatus] or a
  /// [storedState] of another chunk. Pure: never touches the database.
  UserProgressState replayFullChunk({
    required List<ReviewEvent> events,
    required Map<String, FsrsParameterSet> paramSetMap,
    required double targetRetention,
    required String chunkStatus,
    required UserProgressState? storedState,
  }) {
    if (!_chunkStatuses.contains(chunkStatus)) {
      throw ArgumentError.value(
        chunkStatus,
        'chunkStatus',
        'Must be one of ${_chunkStatuses.join(', ')}.',
      );
    }
    if (events.isEmpty) {
      throw ArgumentError('Cannot fully replay an empty event list.');
    }

    final List<ReviewEvent> canonical = _canonicalOrder(events);
    final String chunkId = storedState?.chunkId ?? canonical.first.chunkId;
    _requireSingleChunk(canonical, chunkId);

    final int? recheckSinceUtc =
        storedState != null && storedState.needsRecheck ? storedState.updatedAtUtc : null;
    int splitIndex = canonical.length;
    if (recheckSinceUtc != null) {
      final int firstNewer = canonical
          .indexWhere((ReviewEvent e) => e.timestampUtc > recheckSinceUtc);
      if (firstNewer >= 0) splitIndex = firstNewer;
    }

    UserProgressState state = _applyAll(
      UserProgressState.initial(
        chunkId: chunkId,
        paramSetId: canonical.first.paramSetId,
        updatedAtUtc: canonical.first.timestampUtc,
      ),
      canonical.sublist(0, splitIndex),
      paramSetMap,
      targetRetention,
    );
    if (recheckSinceUtc != null) {
      state = state.copyWith(needsRecheck: true);
    }
    state = _applyAll(
      state,
      canonical.sublist(splitIndex),
      paramSetMap,
      targetRetention,
    );

    final bool archived = chunkStatus == 'archived' ||
        (chunkStatus == 'draft' &&
            storedState?.lifecycleState == LifecycleState.archived);
    return state.copyWith(
      lifecycleState: archived ? LifecycleState.archived : null,
      updatedAtUtc: storedState == null
          ? null
          : math.max(storedState.updatedAtUtc, state.updatedAtUtc),
    );
  }

  static const List<String> _chunkStatuses = <String>['active', 'draft', 'archived'];

  /// Deduplicates by `eventId` and sorts by `(timestampUtc, deviceId, eventId)`.
  static List<ReviewEvent> _canonicalOrder(List<ReviewEvent> events) {
    final Map<String, ReviewEvent> uniqueById = <String, ReviewEvent>{};
    for (final ReviewEvent event in events) {
      uniqueById.putIfAbsent(event.eventId, () => event);
    }

    return uniqueById.values.toList()
      ..sort((ReviewEvent a, ReviewEvent b) {
        final int tsCmp = a.timestampUtc.compareTo(b.timestampUtc);
        if (tsCmp != 0) return tsCmp;
        final int devCmp = a.deviceId.compareTo(b.deviceId);
        if (devCmp != 0) return devCmp;
        return a.eventId.compareTo(b.eventId);
      });
  }

  static void _requireSingleChunk(List<ReviewEvent> canonical, String chunkId) {
    for (final ReviewEvent event in canonical) {
      if (event.chunkId != chunkId) {
        throw ArgumentError(
          'All replayed events must target chunk $chunkId '
          '(found ${event.chunkId}).',
        );
      }
    }
  }

  UserProgressState _applyAll(
    UserProgressState state,
    List<ReviewEvent> canonical,
    Map<String, FsrsParameterSet> paramSetMap,
    double targetRetention,
  ) {
    UserProgressState current = state;
    for (final ReviewEvent event in canonical) {
      final FsrsParameterSet? paramSet = paramSetMap[event.paramSetId];
      if (paramSet == null) {
        throw StateError(
          'Missing FsrsParameterSet for paramSetId: ${event.paramSetId}',
        );
      }
      current = _applier.applyReviewEvent(
        state: current,
        event: event,
        paramSet: paramSet,
        targetRetention: targetRetention,
        strictLifecycleGuards: false,
      );
    }
    return current;
  }
}
