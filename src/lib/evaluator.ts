import type { ConfidenceLevel, FsrsRating } from "./fsrs6";

export interface MinimalPairRule {
  distractor: string;
  whyWrongMd: string;
}

export type AnswerVerdictKind =
  | "exact"
  | "minimal_pair_collision"
  | "diacritic_mismatch"
  | "minor_typo"
  | "incorrect";

export interface TextEvaluationResult {
  kind: AnswerVerdictKind;
  rating: FsrsRating;
  isPassed: boolean;
  feedbackMd: string;
}

function normalizeWhitespaceAndCase(input: string): string {
  return input.trim().replace(/\s+/g, " ").toLowerCase();
}

function stripDiacritics(input: string): string {
  return input
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .normalize("NFC");
}

export function levenshteinDistance(a: string, b: string): number {
  const m = a.length;
  const n = b.length;
  if (m === 0) return n;
  if (n === 0) return m;
  const dp: number[] = Array.from({ length: n + 1 }, (_, i) => i);
  for (let i = 1; i <= m; i++) {
    let prev = dp[0];
    dp[0] = i;
    for (let j = 1; j <= n; j++) {
      const temp = dp[j];
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      dp[j] = Math.min(dp[j] + 1, dp[j - 1] + 1, prev + cost);
      prev = temp;
    }
  }
  return dp[n];
}

/**
 * Language-sensitive text evaluation (SPEC_V4.md Teil 2.5, IT-02).
 * Strict order:
 * (a) Exact match -> Good (3) or Easy (4) if confidence===3 && fast && no hints
 * (b) Minimal pair / known distractor -> ALWAYS Again (1) with specific whyWrongMd
 * (c) Diacritic-only difference without minimal pair collision -> Hard (2)
 * (d) Levenshtein === 1 ONLY when length >= 5 without minimal pair collision -> Hard (2)
 * (e) Otherwise -> Again (1)
 */
export function evaluateTextAnswer(params: {
  userInput: string;
  expectedAnswer: string;
  strictMinimalPairs: readonly MinimalPairRule[];
  confidence?: ConfidenceLevel | null;
  responseTimeMs?: number;
  hintsUsed?: number;
}): TextEvaluationResult {
  const normUser = normalizeWhitespaceAndCase(params.userInput);
  const normExpected = normalizeWhitespaceAndCase(params.expectedAnswer);
  const hintsUsed = params.hintsUsed ?? 0;

  // (a) Exact match
  if (normUser === normExpected) {
    const canBeEasy =
      hintsUsed === 0 &&
      params.confidence === 3 &&
      (params.responseTimeMs ?? Infinity) <= 4000;
    const rawRating: FsrsRating = canBeEasy ? 4 : 3;
    const finalRating: FsrsRating =
      hintsUsed >= 1 && rawRating > 2 ? 2 : rawRating;

    return {
      kind: "exact",
      rating: finalRating,
      isPassed: true,
      feedbackMd:
        hintsUsed >= 1
          ? `Korrekt („${params.expectedAnswer}“). Da ein Hinweis genutzt wurde, wird maximal „Schwer“ gewertet.`
          : `Exakt richtig: „${params.expectedAnswer}“.`,
    };
  }

  // (b) Minimal pairs / known distractors BEFORE any accent or Levenshtein tolerance
  for (const pair of params.strictMinimalPairs) {
    if (normUser === normalizeWhitespaceAndCase(pair.distractor)) {
      return {
        kind: "minimal_pair_collision",
        rating: 1,
        isPassed: false,
        feedbackMd: pair.whyWrongMd,
      };
    }
  }

  // (c) Pure diacritic / accent mismatch (no minimal pair collision)
  if (stripDiacritics(normUser) === stripDiacritics(normExpected)) {
    return {
      kind: "diacritic_mismatch",
      rating: 2,
      isPassed: true,
      feedbackMd: `Fast richtig – achte auf den Akzent bzw. das Sonderzeichen: „${params.expectedAnswer}“.`,
    };
  }

  // (d) Single typo only when normalized target length >= 5
  const dist = levenshteinDistance(normUser, normExpected);
  if (normExpected.length >= 5 && dist === 1) {
    return {
      kind: "minor_typo",
      rating: 2,
      isPassed: true,
      feedbackMd: `Kleiner Tippfehler erkannt. Die exakte Schreibweise lautet „${params.expectedAnswer}“.`,
    };
  }

  // (e) Incorrect
  return {
    kind: "incorrect",
    rating: 1,
    isPassed: false,
    feedbackMd: `Gesucht war „${params.expectedAnswer}“. Lies dir die Eselsbrücke noch einmal ruhig durch.`,
  };
}

export function canRevealConnectionExamples(
  userInput: string,
  elapsedMs: number
): boolean {
  return userInput.trim().length >= 3 || elapsedMs >= 20000;
}

export interface CalibrationSample {
  confidence: ConfidenceLevel;
  passed: boolean;
}

export interface CalibrationMetrics {
  sampleCount: number;
  expectedAccuracy: number;
  objectiveAccuracy: number;
  delta: number;
  shouldTriggerCalibrationCheck: boolean;
}

const CONFIDENCE_EXPECTED_MAP: Record<ConfidenceLevel, number> = {
  1: 0.33,
  2: 0.66,
  3: 0.95,
};

export function evaluateConfidenceCalibration(
  samples: readonly CalibrationSample[]
): CalibrationMetrics {
  if (samples.length === 0) {
    return {
      sampleCount: 0,
      expectedAccuracy: 0,
      objectiveAccuracy: 0,
      delta: 0,
      shouldTriggerCalibrationCheck: false,
    };
  }
  const expectedSum = samples.reduce(
    (sum, s) => sum + CONFIDENCE_EXPECTED_MAP[s.confidence],
    0
  );
  const actualSum = samples.reduce((sum, s) => sum + (s.passed ? 1 : 0), 0);
  const expectedAccuracy = expectedSum / samples.length;
  const objectiveAccuracy = actualSum / samples.length;
  const delta = expectedAccuracy - objectiveAccuracy;

  return {
    sampleCount: samples.length,
    expectedAccuracy,
    objectiveAccuracy,
    delta,
    shouldTriggerCalibrationCheck: samples.length >= 5 && delta > 0.12,
  };
}

export function enforceConfidenceCap(
  rating: FsrsRating,
  confidence: ConfidenceLevel | null | undefined
): FsrsRating {
  if (rating === 4 && confidence !== 3) {
    return 3;
  }
  return rating;
}

export interface MemoryChunkScore {
  chunkId: string;
  mistakes: number;
  rating: FsrsRating;
  isTransferChunk: boolean;
}

/**
 * Individual per-chunk scoring for Deep Match Memory (SPEC_V4.md Teil 2.4, UT-03).
 * No collective punishment across the 6 chunks!
 */
export function scoreDeepMatchMemoryRound(params: {
  chunkIds: readonly string[];
  mistakesByChunk: Record<string, number>;
  transferChunkId: string;
  transferPassed: boolean;
  transferConfidence?: ConfidenceLevel | null;
}): MemoryChunkScore[] {
  return params.chunkIds.map((chunkId) => {
    const mistakes = params.mistakesByChunk[chunkId] ?? 0;
    const isTransfer = chunkId === params.transferChunkId;
    let rating: FsrsRating;

    if (mistakes >= 2 || (isTransfer && !params.transferPassed)) {
      rating = 1;
    } else if (mistakes === 1) {
      rating = 2;
    } else if (isTransfer && params.transferPassed && params.transferConfidence === 3) {
      rating = 4;
    } else {
      rating = 3;
    }

    return { chunkId, mistakes, rating, isTransferChunk: isTransfer };
  });
}

export function selectMemoryTransferChunk(
  chunkIds: readonly string[],
  mistakesByChunk: Record<string, number>,
  stabilityByChunk: Record<string, number>
): string {
  const sorted = [...chunkIds].sort((a, b) => {
    const mA = mistakesByChunk[a] ?? 0;
    const mB = mistakesByChunk[b] ?? 0;
    if (mA !== mB) return mB - mA;
    const sA = stabilityByChunk[a] ?? 0;
    const sB = stabilityByChunk[b] ?? 0;
    if (sA !== sB) return sA - sB;
    return a.localeCompare(b);
  });
  return sorted[0];
}
