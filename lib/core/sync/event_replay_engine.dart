import 'dart:math' as math;

import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/fsrs/review_event_applier.dart';

/// Deterministic, clock-free event-sourcing replay engine and clock-drift clamper.
///
/// Strictly forbids reading the wall clock; every calculation uses integer
/// Unix-Epoch seconds (UTC) embedded inside [ReviewEvent]s and explicit anchors.
class EventReplayEngine {
  const EventReplayEngine({
    ReviewEventApplier applier = const ReviewEventApplier(),
  }) : _applier = applier;

  /// Maximum tolerated clock skew into the future (5 minutes = 300 seconds).
  static const int maxClockDriftAheadSeconds = 300;

  final ReviewEventApplier _applier;

  /// Applies deterministic client-side clock-drift clamping during segment import.
  ///
  /// Preserves [ReviewEvent.rawTimestampUtc] untouched and clamps only
  /// [ReviewEvent.timestampUtc] (both integer Unix-Epoch seconds UTC).
  static List<ReviewEvent> clampSegmentClockDrift({
    required List<ReviewEvent> segmentEvents,
    required int syncAnchorUtc,
    Map<String, int>? initialPrevDeviceTimestamps,
  }) {
    final Map<String, int> prevByDevice = initialPrevDeviceTimestamps == null
        ? <String, int>{}
        : Map<String, int>.from(initialPrevDeviceTimestamps);
    final List<ReviewEvent> result = <ReviewEvent>[];

    for (final ReviewEvent event in segmentEvents) {
      final int rawTs = event.rawTimestampUtc;
      final int? prevTs = prevByDevice[event.deviceId];
      final int clampedTs;

      if (prevTs == null) {
        clampedTs =
            rawTs > syncAnchorUtc + maxClockDriftAheadSeconds ? syncAnchorUtc : rawTs;
      } else if (rawTs > syncAnchorUtc + maxClockDriftAheadSeconds ||
          rawTs <= prevTs) {
        clampedTs = math.max(prevTs + 1, math.min(rawTs, syncAnchorUtc));
      } else {
        clampedTs = rawTs;
      }

      prevByDevice[event.deviceId] = clampedTs;
      result.add(event.copyWith(timestampUtc: clampedTs));
    }

    return result;
  }

  /// Deduplicates [events] by `eventId`, sorts canonically by
  /// `(timestampUtc ASC, deviceId ASC, eventId ASC)`, and replays them onto
  /// [initialState] (or a fresh initial state).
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

    final Map<String, ReviewEvent> uniqueById = <String, ReviewEvent>{};
    for (final ReviewEvent event in events) {
      uniqueById.putIfAbsent(event.eventId, () => event);
    }

    final List<ReviewEvent> canonical = uniqueById.values.toList()
      ..sort((ReviewEvent a, ReviewEvent b) {
        final int tsCmp = a.timestampUtc.compareTo(b.timestampUtc);
        if (tsCmp != 0) return tsCmp;
        final int devCmp = a.deviceId.compareTo(b.deviceId);
        if (devCmp != 0) return devCmp;
        return a.eventId.compareTo(b.eventId);
      });

    final String expectedChunkId = initialState?.chunkId ?? canonical.first.chunkId;
    for (final ReviewEvent event in canonical) {
      if (event.chunkId != expectedChunkId) {
        throw ArgumentError(
          'All replayed events must target chunk $expectedChunkId '
          '(found ${event.chunkId}).',
        );
      }
    }

    UserProgressState state = initialState ??
        UserProgressState.initial(
          chunkId: expectedChunkId,
          paramSetId: canonical.first.paramSetId,
          updatedAtUtc: canonical.first.timestampUtc,
        );

    for (final ReviewEvent event in canonical) {
      final FsrsParameterSet? paramSet = paramSetMap[event.paramSetId];
      if (paramSet == null) {
        throw StateError(
          'Missing FsrsParameterSet for paramSetId: ${event.paramSetId}',
        );
      }
      state = _applier.applyReviewEvent(
        state: state,
        event: event,
        paramSet: paramSet,
        targetRetention: targetRetention,
      );
    }

    return state;
  }
}
