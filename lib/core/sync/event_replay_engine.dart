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
        strictLifecycleGuards: false,
      );
    }

    return state;
  }
}
