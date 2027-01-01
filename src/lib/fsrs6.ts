export type LifecycleState =
  | "LOCKED"
  | "INTRODUCED"
  | "IN_SRS"
  | "MASTERED"
  | "LEECH_PAUSED"
  | "ARCHIVED";

export type ReviewPhase =
  | "comprehension"
  | "srs_recall"
  | "leech_rehab"
  | "calibration";

export type ReviewOutcome = "passed" | "failed" | "skipped";
export type FsrsRating = 1 | 2 | 3 | 4;
export type ConfidenceLevel = 1 | 2 | 3;

export interface UserProgressState {
  chunkId: string;
  paramSetId: string;
  lifecycleState: LifecycleState;
  learningStepIndex: number;
  fsrsStability: number;
  fsrsDifficulty: number;
  reps: number;
  lapsesTotal: number;
  lapsesSinceLeech: number;
  lastReviewUtc: number | null;
  nextReviewUtc: number | null;
  needsRecheck: boolean;
  lastEventId: string | null;
  updatedAtUtc: number;
}

export interface ReviewEvent {
  eventId: string;
  chunkId: string;
  taskId?: string;
  sessionGroupId?: string;
  deviceId: string;
  phase: ReviewPhase;
  outcome: ReviewOutcome;
  fsrsRating: FsrsRating | null;
  confidenceLevel?: ConfidenceLevel | null;
  elaborationTimeMs: number;
  paramSetId: string;
  rawTimestampUtc: number;
  timestampUtc: number;
}

export const FSRS6_DEFAULT_WEIGHTS: readonly number[] = [
  0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, 0.001, 1.8722, 0.1666,
  0.796, 1.4835, 0.0614, 0.2629, 1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658,
  0.1542,
];

function clamp(val: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, val));
}

export function computeDecayFactor(w20: number): number {
  return Math.pow(0.9, -1.0 / w20) - 1.0;
}

export function retrievability(
  elapsedDays: number,
  stability: number,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  if (stability <= 0) return 0;
  const t = Math.max(0, elapsedDays);
  const w20 = weights[20];
  const factor = computeDecayFactor(w20);
  return Math.pow(1.0 + factor * (t / stability), -w20);
}

export function nextIntervalDays(
  stability: number,
  targetRetention: number,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  const r = clamp(targetRetention, 0.8, 0.95);
  const w20 = weights[20];
  const factor = computeDecayFactor(w20);
  return (stability / factor) * (Math.pow(r, -1.0 / w20) - 1.0);
}

export function initialStability(
  rating: FsrsRating,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  return weights[rating - 1];
}

export function initialDifficulty(
  rating: FsrsRating,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  return clamp(weights[4] - Math.exp(weights[5] * (rating - 1)) + 1.0, 1.0, 10.0);
}

export function updateDifficulty(
  difficulty: number,
  rating: FsrsRating,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  const deltaD = -weights[6] * (rating - 3);
  const dPrime = difficulty + deltaD * ((10.0 - difficulty) / 9.0);
  const d0Easy = initialDifficulty(4, weights);
  return clamp(weights[7] * d0Easy + (1.0 - weights[7]) * dPrime, 1.0, 10.0);
}

export function updateStability(
  stability: number,
  difficulty: number,
  retrievabilityVal: number,
  elapsedDays: number,
  rating: FsrsRating,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): number {
  if (elapsedDays < 1.0) {
    let sInc =
      Math.exp(weights[17] * (rating - 3 + weights[18])) *
      Math.pow(Math.max(0.01, stability), -weights[19]);
    if (rating >= 3) {
      sInc = Math.max(1.0, sInc);
    }
    return Math.max(0.01, stability * sInc);
  }

  if (rating === 1) {
    const sFail =
      weights[11] *
      Math.pow(difficulty, -weights[12]) *
      (Math.pow(stability + 1.0, weights[13]) - 1.0) *
      Math.exp(weights[14] * (1.0 - retrievabilityVal));
    return Math.max(0.01, Math.min(sFail, stability));
  }

  const hardPenalty = rating === 2 ? weights[15] : 1.0;
  const easyBonus = rating === 4 ? weights[16] : 1.0;
  const growth =
    Math.exp(weights[8]) *
      (11.0 - difficulty) *
      Math.pow(stability, -weights[9]) *
      (Math.exp(weights[10] * (1.0 - retrievabilityVal)) - 1.0) *
      hardPenalty *
      easyBonus +
    1.0;
  return Math.max(0.01, stability * growth);
}

/**
 * Fixes timestampUtc once on the writing device (SPEC_V4.md, Serverless
 * Event-Sourcing Sync). prevDeviceTimestampUtc is the largest timestampUtc this
 * device has assigned across all chunks, or null for its first event.
 */
export function resolveDeviceEventTimestamp(
  rawTimestampUtc: number,
  prevDeviceTimestampUtc: number | null
): number {
  return prevDeviceTimestampUtc === null
    ? rawTimestampUtc
    : Math.max(rawTimestampUtc, prevDeviceTimestampUtc + 1);
}

/**
 * Assigns timestampUtc to newly created events before they are applied or
 * stored. Only for events written on this device, never for imported ones.
 */
export function fixDeviceEventTimestamps(
  storedEvents: readonly ReviewEvent[],
  newEvents: readonly ReviewEvent[]
): ReviewEvent[] {
  const latestByDevice = new Map<string, number>();
  for (const ev of storedEvents) {
    const latest = latestByDevice.get(ev.deviceId);
    if (latest === undefined || ev.timestampUtc > latest) {
      latestByDevice.set(ev.deviceId, ev.timestampUtc);
    }
  }
  return newEvents.map((ev) => {
    const timestampUtc = resolveDeviceEventTimestamp(
      ev.rawTimestampUtc,
      latestByDevice.get(ev.deviceId) ?? null
    );
    latestByDevice.set(ev.deviceId, timestampUtc);
    return { ...ev, timestampUtc };
  });
}

/**
 * Pure, deterministic FSRS-6 state transition (SPEC_V4.md Teil 3.3 & 3.4).
 * Never calls Date.now(); uses only event.timestampUtc (Unix epoch seconds).
 * elaborationTimeMs never alters difficulty or stability.
 */
export function applyReviewEvent(
  state: UserProgressState,
  event: ReviewEvent,
  targetRetention = 0.9,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): UserProgressState {
  const ts = event.timestampUtc;

  if (event.phase === "comprehension") {
    if (event.outcome === "passed") {
      return {
        ...state,
        lifecycleState: "IN_SRS",
        learningStepIndex: 0,
        lastReviewUtc: ts,
        nextReviewUtc: ts + 600,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      };
    }
    return {
      ...state,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    };
  }

  if (event.phase === "leech_rehab") {
    if (event.outcome === "passed") {
      return {
        ...state,
        lifecycleState: "IN_SRS",
        lapsesSinceLeech: 0,
        learningStepIndex: 0,
        lastReviewUtc: ts,
        nextReviewUtc: ts + 600,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      };
    }
    return {
      ...state,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    };
  }

  if (event.phase === "calibration") {
    if (event.outcome === "failed" && state.lifecycleState === "MASTERED") {
      return {
        ...state,
        lifecycleState: "IN_SRS",
        lastReviewUtc: ts,
        nextReviewUtc: ts + 86400,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      };
    }
    return {
      ...state,
      lastReviewUtc: ts,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    };
  }

  // phase === 'srs_recall'
  const rating = event.fsrsRating;
  if (rating === null) {
    return { ...state, lastEventId: event.eventId, updatedAtUtc: ts };
  }

  // 10 Min Learning-Step (learningStepIndex === 0)
  if (state.learningStepIndex === 0) {
    if (rating === 1) {
      const lapsesTotal = state.lapsesTotal + 1;
      const lapsesSinceLeech = state.lapsesSinceLeech + 1;
      const isLeech = lapsesSinceLeech >= 4;
      return {
        ...state,
        lifecycleState: isLeech ? "LEECH_PAUSED" : "IN_SRS",
        learningStepIndex: 0,
        lapsesTotal,
        lapsesSinceLeech,
        lastReviewUtc: ts,
        nextReviewUtc: isLeech ? null : ts + 600,
        lastEventId: event.eventId,
        updatedAtUtc: ts,
      };
    }

    const s0 = initialStability(rating, weights);
    const d0 = initialDifficulty(rating, weights);
    const intervalDays = Math.max(1.0, nextIntervalDays(s0, targetRetention, weights));
    return {
      ...state,
      lifecycleState: "IN_SRS",
      learningStepIndex: 1,
      fsrsStability: s0,
      fsrsDifficulty: d0,
      reps: state.reps + 1,
      lastReviewUtc: ts,
      nextReviewUtc: ts + Math.round(intervalDays * 86400),
      needsRecheck: false,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    };
  }

  // Regular SRS recall (learningStepIndex >= 1)
  const elapsedDays =
    state.lastReviewUtc === null
      ? 0.0
      : Math.max(0.0, (ts - state.lastReviewUtc) / 86400.0);
  const currentS = Math.max(0.01, state.fsrsStability);
  const rVal = retrievability(elapsedDays, currentS, weights);
  const newD = updateDifficulty(state.fsrsDifficulty, rating, weights);
  const newS = updateStability(
    currentS,
    state.fsrsDifficulty,
    rVal,
    elapsedDays,
    rating,
    weights
  );

  if (rating === 1) {
    const lapsesTotal = state.lapsesTotal + 1;
    const lapsesSinceLeech = state.lapsesSinceLeech + 1;
    const isLeech = lapsesSinceLeech >= 4;
    return {
      ...state,
      lifecycleState: isLeech ? "LEECH_PAUSED" : "IN_SRS",
      fsrsStability: newS,
      fsrsDifficulty: newD,
      lapsesTotal,
      lapsesSinceLeech,
      lastReviewUtc: ts,
      nextReviewUtc: isLeech ? null : ts + 600,
      needsRecheck: false,
      lastEventId: event.eventId,
      updatedAtUtc: ts,
    };
  }

  const nextReps = state.reps + 1;
  const intervalDays = Math.max(1.0, nextIntervalDays(newS, targetRetention, weights));
  const becomesMastered =
    state.lifecycleState === "IN_SRS" &&
    newS >= 21.0 &&
    nextReps >= 4 &&
    rating >= 3;

  return {
    ...state,
    lifecycleState: becomesMastered ? "MASTERED" : state.lifecycleState,
    fsrsStability: newS,
    fsrsDifficulty: newD,
    reps: nextReps,
    lastReviewUtc: ts,
    nextReviewUtc: ts + Math.round(intervalDays * 86400),
    needsRecheck: false,
    lastEventId: event.eventId,
    updatedAtUtc: ts,
  };
}

export function replayChunkEvents(
  initialState: UserProgressState,
  events: readonly ReviewEvent[],
  targetRetention = 0.9,
  weights: readonly number[] = FSRS6_DEFAULT_WEIGHTS
): UserProgressState {
  const uniqueById = new Map<string, ReviewEvent>();
  for (const ev of events) {
    if (!uniqueById.has(ev.eventId)) {
      uniqueById.set(ev.eventId, ev);
    }
  }
  const sorted = Array.from(uniqueById.values()).sort((a, b) => {
    if (a.timestampUtc !== b.timestampUtc) return a.timestampUtc - b.timestampUtc;
    if (a.deviceId !== b.deviceId) return a.deviceId.localeCompare(b.deviceId);
    return a.eventId.localeCompare(b.eventId);
  });

  return sorted.reduce(
    (acc, ev) => applyReviewEvent(acc, ev, targetRetention, weights),
    initialState
  );
}
