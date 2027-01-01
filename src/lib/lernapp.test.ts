import test from "node:test";
import assert from "node:assert/strict";
import {
  applyReviewEvent,
  fixDeviceEventTimestamps,
  FSRS6_DEFAULT_WEIGHTS,
  replayChunkEvents,
  resolveDeviceEventTimestamp,
  retrievability,
  type ReviewEvent,
  type UserProgressState,
} from "./fsrs6";
import {
  canRevealConnectionExamples,
  evaluateConfidenceCalibration,
  evaluateTextAnswer,
  scoreDeepMatchMemoryRound,
  selectMemoryTransferChunk,
} from "./evaluator";
import { buildSessionQueue, validatePrerequisiteDag } from "./session";
import {
  BASE_SEED_UTC,
  CONCEPT_NODES,
  CONCEPT_PREREQUISITES,
  createInitialProgressMap,
  MICRO_CHUNKS,
} from "./seedData";

function makeBaseState(chunkId = "c1"): UserProgressState {
  return {
    chunkId,
    paramSetId: "fsrs6_default_v1",
    lifecycleState: "INTRODUCED",
    learningStepIndex: 0,
    fsrsStability: 0,
    fsrsDifficulty: 5.0,
    reps: 0,
    lapsesTotal: 0,
    lapsesSinceLeech: 0,
    lastReviewUtc: null,
    nextReviewUtc: null,
    needsRecheck: false,
    lastEventId: null,
    updatedAtUtc: 0,
  };
}

test("UT-01: FSRS-6 R(S,S) == 0.90 exact & 10-min Cold-Start Learning-Step", () => {
  for (const s of [0.5, 2.3065, 10, 42.5]) {
    const r = retrievability(s, s, FSRS6_DEFAULT_WEIGHTS);
    assert.ok(Math.abs(r - 0.9) < 1e-12, `Expected 0.90, got ${r}`);
  }

  const t0 = 1_700_000_000;
  const s1 = applyReviewEvent(makeBaseState(), {
    eventId: "e1",
    chunkId: "c1",
    deviceId: "devA",
    phase: "comprehension",
    outcome: "passed",
    fsrsRating: null,
    elaborationTimeMs: 25_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: t0,
    timestampUtc: t0,
  });

  assert.equal(s1.lifecycleState, "IN_SRS");
  assert.equal(s1.learningStepIndex, 0);
  assert.equal(s1.reps, 0);
  assert.equal(s1.nextReviewUtc, t0 + 600);

  const s2 = applyReviewEvent(s1, {
    eventId: "e2",
    chunkId: "c1",
    deviceId: "devA",
    phase: "srs_recall",
    outcome: "passed",
    fsrsRating: 3,
    elaborationTimeMs: 42_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: t0 + 600,
    timestampUtc: t0 + 600,
  });

  assert.equal(s2.learningStepIndex, 1);
  assert.equal(s2.reps, 1);
  assert.ok((s2.nextReviewUtc ?? 0) >= t0 + 600 + 86400);
});

test("UT-04 & UT-05: Leech rehab never loops on Good & elaborationTimeMs never alters D/S", () => {
  const t0 = 1_700_000_000;
  let state = applyReviewEvent(makeBaseState(), {
    eventId: "e0",
    chunkId: "c1",
    deviceId: "devA",
    phase: "comprehension",
    outcome: "passed",
    fsrsRating: null,
    elaborationTimeMs: 5_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: t0,
    timestampUtc: t0,
  });

  // Pass learning step
  state = applyReviewEvent(state, {
    eventId: "e1",
    chunkId: "c1",
    deviceId: "devA",
    phase: "srs_recall",
    outcome: "passed",
    fsrsRating: 3,
    elaborationTimeMs: 2_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: t0 + 600,
    timestampUtc: t0 + 600,
  });

  // 4 lapses -> LEECH_PAUSED
  for (let i = 1; i <= 4; i++) {
    const ts = t0 + i * 86400 * 2;
    state = applyReviewEvent(state, {
      eventId: `lapse_${i}`,
      chunkId: "c1",
      deviceId: "devA",
      phase: "srs_recall",
      outcome: "failed",
      fsrsRating: 1,
      elaborationTimeMs: 1_000,
      paramSetId: "fsrs6_default_v1",
      rawTimestampUtc: ts,
      timestampUtc: ts,
    });
  }
  assert.equal(state.lifecycleState, "LEECH_PAUSED");
  assert.equal(state.lapsesTotal, 4);
  assert.equal(state.lapsesSinceLeech, 4);

  // Rehab
  const rehabTs = t0 + 86400 * 10;
  state = applyReviewEvent(state, {
    eventId: "rehab_1",
    chunkId: "c1",
    deviceId: "devA",
    phase: "leech_rehab",
    outcome: "passed",
    fsrsRating: null,
    elaborationTimeMs: 35_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: rehabTs,
    timestampUtc: rehabTs,
  });
  assert.equal(state.lifecycleState, "IN_SRS");
  assert.equal(state.lapsesSinceLeech, 0);
  assert.equal(state.lapsesTotal, 4);

  // Subsequent Good reviews never loop back to LEECH_PAUSED
  const goodFast = applyReviewEvent(state, {
    eventId: "g_fast",
    chunkId: "c1",
    deviceId: "devA",
    phase: "srs_recall",
    outcome: "passed",
    fsrsRating: 3,
    elaborationTimeMs: 1_200,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: rehabTs + 600,
    timestampUtc: rehabTs + 600,
  });
  const goodSlow = applyReviewEvent(state, {
    eventId: "g_slow",
    chunkId: "c1",
    deviceId: "devA",
    phase: "srs_recall",
    outcome: "passed",
    fsrsRating: 3,
    elaborationTimeMs: 180_000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: rehabTs + 600,
    timestampUtc: rehabTs + 600,
  });

  assert.equal(goodFast.lifecycleState, "IN_SRS");
  assert.equal(goodFast.fsrsStability, goodSlow.fsrsStability);
  assert.equal(goodFast.fsrsDifficulty, goodSlow.fsrsDifficulty);
});

test("UT-05b: Out-of-order replay is deterministic & writing device fixes timestamps once", () => {
  const anchor = 1_750_000_000;
  assert.equal(resolveDeviceEventTimestamp(anchor + 500, null), anchor + 500);
  assert.equal(resolveDeviceEventTimestamp(anchor + 500, anchor), anchor + 500);
  assert.equal(resolveDeviceEventTimestamp(anchor, anchor), anchor + 1);
  assert.equal(resolveDeviceEventTimestamp(anchor - 50, anchor - 20), anchor - 19);

  const e1: ReviewEvent = {
    eventId: "01_a",
    chunkId: "c1",
    deviceId: "devA",
    phase: "comprehension",
    outcome: "passed",
    fsrsRating: null,
    elaborationTimeMs: 5000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: anchor - 20 * 86400,
    timestampUtc: anchor - 20 * 86400,
  };
  const e2: ReviewEvent = {
    eventId: "02_b",
    chunkId: "c1",
    deviceId: "devB",
    phase: "srs_recall",
    outcome: "passed",
    fsrsRating: 3,
    elaborationTimeMs: 3000,
    paramSetId: "fsrs6_default_v1",
    rawTimestampUtc: anchor - 20 * 86400 + 600,
    timestampUtc: anchor - 20 * 86400 + 600,
  };

  const forward = replayChunkEvents(makeBaseState(), [e1, e2, e1]);
  const reversed = replayChunkEvents(makeBaseState(), [e2, e1]);
  assert.deepEqual(forward, reversed);

  // Same-second batch on one device, then a clock rollback on another chunk
  const draft = (eventId: string, chunkId: string, raw: number): ReviewEvent => ({
    ...e2,
    eventId,
    chunkId,
    deviceId: "devA",
    rawTimestampUtc: raw,
    timestampUtc: raw,
  });
  const batch = fixDeviceEventTimestamps(
    [],
    [draft("b1", "c1", anchor), draft("b2", "c2", anchor)]
  );
  const rollback = fixDeviceEventTimestamps(batch, [draft("b3", "c3", anchor - 100)]);
  assert.deepEqual(
    [...batch, ...rollback].map((e) => e.timestampUtc),
    [anchor, anchor + 1, anchor + 2]
  );
  assert.deepEqual(
    [...batch, ...rollback].map((e) => e.rawTimestampUtc),
    [anchor, anchor, anchor - 100]
  );

  // Another device's timestamps never influence this device
  const [otherDevice] = fixDeviceEventTimestamps(
    [{ ...e2, timestampUtc: anchor + 9_999 }],
    [draft("b4", "c1", anchor)]
  );
  assert.equal(otherDevice.timestampUtc, anchor);
});

test("IT-02: Minimal pairs fail strictly & ConnectionSmith 20s/3-char lock works", () => {
  const patoChunk = MICRO_CHUNKS.find((c) => c.chunkId === "es_a1_042_el_pato")!;

  const resPlato = evaluateTextAnswer({
    userInput: "el plato",
    expectedAnswer: patoChunk.expectedAnswer,
    strictMinimalPairs: patoChunk.strictMinimalPairs,
  });
  assert.equal(resPlato.rating, 1);
  assert.equal(resPlato.kind, "minimal_pair_collision");

  const resPata = evaluateTextAnswer({
    userInput: "la pata",
    expectedAnswer: patoChunk.expectedAnswer,
    strictMinimalPairs: patoChunk.strictMinimalPairs,
  });
  assert.equal(resPata.rating, 1);
  assert.equal(resPata.kind, "minimal_pair_collision");

  assert.equal(canRevealConnectionExamples("ab", 19_999), false);
  assert.equal(canRevealConnectionExamples("abc", 500), true);
  assert.equal(canRevealConnectionExamples("", 20_000), true);
});

test("UT-03: DeepMatchMemory individual chunk scoring & Confidence calibration", () => {
  const ids = ["c1", "c2", "c3", "c4", "c5", "c6"];
  const mistakes = { c1: 0, c2: 1, c3: 2, c4: 0, c5: 0, c6: 0 };
  const stabilities = { c1: 5, c2: 5, c3: 5, c4: 5, c5: 5, c6: 2 };
  const transfer = selectMemoryTransferChunk(ids, mistakes, stabilities);
  assert.equal(transfer, "c3");

  const scores = scoreDeepMatchMemoryRound({
    chunkIds: ids,
    mistakesByChunk: mistakes,
    transferChunkId: "c1",
    transferPassed: true,
    transferConfidence: 3,
  });
  assert.equal(scores.find((s) => s.chunkId === "c1")?.rating, 4);
  assert.equal(scores.find((s) => s.chunkId === "c2")?.rating, 2);
  assert.equal(scores.find((s) => s.chunkId === "c3")?.rating, 1);
  assert.equal(scores.find((s) => s.chunkId === "c4")?.rating, 3);

  const cal = evaluateConfidenceCalibration([
    { confidence: 3, passed: false },
    { confidence: 3, passed: false },
    { confidence: 3, passed: true },
    { confidence: 3, passed: true },
    { confidence: 3, passed: true },
  ]);
  assert.equal(cal.shouldTriggerCalibrationCheck, true);
});

test("UT-02: DAG validation rejects cycles & SessionQueueBuilder enforces seconds budget and backlog guard", () => {
  const seedDag = validatePrerequisiteDag(CONCEPT_NODES, CONCEPT_PREREQUISITES);
  assert.equal(seedDag.isValid, true);

  const cycleDag = validatePrerequisiteDag(CONCEPT_NODES, [
    ...CONCEPT_PREREQUISITES,
    {
      conceptId: "es_c1_restaurant_basis",
      prerequisiteConceptId: "es_c3_vergangenheit_beruf",
    },
  ]);
  assert.equal(cycleDag.isValid, false);

  const progress = createInitialProgressMap(BASE_SEED_UTC);
  const candidates = MICRO_CHUNKS.map((c) => ({
    chunkId: c.chunkId,
    conceptId: c.conceptId,
    moduleId: c.moduleId,
    title: c.title,
    hasMemoryPairs: true,
    supportsConceptSorter: Boolean(c.sorterExamples?.length),
    progress: progress[c.chunkId],
  }));

  const queue2 = buildSessionQueue({
    candidates,
    budgetMinutes: 2,
    nowUtc: BASE_SEED_UTC,
    targetRetention: 0.9,
    includeWarmUp: true,
  });
  assert.ok(queue2.usedSeconds <= 120);
  assert.equal(queue2.backlogProtected, true);
  assert.equal(queue2.newChunksPlanned, 0);

  const queue10 = buildSessionQueue({
    candidates,
    budgetMinutes: 10,
    nowUtc: BASE_SEED_UTC,
    targetRetention: 0.9,
    includeWarmUp: true,
  });
  assert.ok(queue10.usedSeconds <= 600);
  assert.ok(queue10.tasks.some((t) => t.kind === "deep_match_memory"));
});
