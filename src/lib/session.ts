import { retrievability, type LifecycleState, type UserProgressState } from "./fsrs6";

export interface ConceptNode {
  conceptId: string;
  moduleId: string;
  title: string;
  summaryMd: string;
  sortOrder: number;
}

export interface ConceptPrerequisite {
  conceptId: string;
  prerequisiteConceptId: string;
}

export interface DagValidationResult {
  isValid: boolean;
  errors: string[];
}

export function validatePrerequisiteDag(
  nodes: readonly ConceptNode[],
  edges: readonly ConceptPrerequisite[]
): DagValidationResult {
  const errors: string[] = [];
  const nodeIds = new Set(nodes.map((n) => n.conceptId));
  const adjacency = new Map<string, string[]>();

  for (const id of nodeIds) {
    adjacency.set(id, []);
  }

  for (const edge of edges) {
    if (edge.conceptId === edge.prerequisiteConceptId) {
      errors.push(`Selbstreferenz erkannt: ${edge.conceptId}`);
      continue;
    }
    if (!nodeIds.has(edge.conceptId)) {
      errors.push(`Unbekannter Knoten: ${edge.conceptId}`);
      continue;
    }
    if (!nodeIds.has(edge.prerequisiteConceptId)) {
      errors.push(
        `Fehlender Zielknoten: ${edge.prerequisiteConceptId} (referenziert von ${edge.conceptId})`
      );
      continue;
    }
    adjacency.get(edge.conceptId)!.push(edge.prerequisiteConceptId);
  }

  // 3-color DFS cycle detection (0=unvisited, 1=visiting, 2=visited)
  const color = new Map<string, 0 | 1 | 2>();
  for (const id of nodeIds) color.set(id, 0);

  const dfs = (id: string, stack: string[]) => {
    color.set(id, 1);
    for (const prereq of adjacency.get(id) ?? []) {
      const c = color.get(prereq) ?? 0;
      if (c === 1) {
        const cycleStart = stack.indexOf(prereq);
        const path = [...stack.slice(cycleStart), prereq].join(" -> ");
        errors.push(`Zyklus erkannt: ${path}`);
      } else if (c === 0) {
        dfs(prereq, [...stack, prereq]);
      }
    }
    color.set(id, 2);
  };

  for (const id of nodeIds) {
    if (color.get(id) === 0) {
      dfs(id, [id]);
    }
  }

  return { isValid: errors.length === 0, errors };
}

export function getUnlockedConceptIds(
  nodes: readonly ConceptNode[],
  edges: readonly ConceptPrerequisite[],
  conceptStates: Record<string, LifecycleState>
): string[] {
  const prereqsByConcept = new Map<string, string[]>();
  for (const n of nodes) prereqsByConcept.set(n.conceptId, []);
  for (const e of edges) {
    prereqsByConcept.get(e.conceptId)?.push(e.prerequisiteConceptId);
  }

  return nodes
    .filter((n) => {
      const prereqs = prereqsByConcept.get(n.conceptId) ?? [];
      return prereqs.every((pId) => {
        const st = conceptStates[pId];
        return st === "IN_SRS" || st === "MASTERED";
      });
    })
    .map((n) => n.conceptId);
}

export type SessionTaskKind =
  | "brain_warmup"
  | "learning_step"
  | "deep_match_memory"
  | "cloze_builder"
  | "concept_sorter"
  | "leech_rehab"
  | "connection_smith";

export interface PlannedSessionTask {
  id: string;
  kind: SessionTaskKind;
  title: string;
  estimatedSeconds: number;
  chunkIds: string[];
  conceptId: string;
  priorityReason: string;
}

export interface SessionQueueResult {
  budgetSeconds: number;
  usedSeconds: number;
  overdueVolumeSeconds: number;
  backlogProtected: boolean;
  newChunksPlanned: number;
  tasks: PlannedSessionTask[];
}

export interface QueueChunkCandidate {
  chunkId: string;
  conceptId: string;
  moduleId: string;
  title: string;
  hasMemoryPairs: boolean;
  supportsConceptSorter: boolean;
  progress: UserProgressState;
}

/**
 * True seconds-based SessionQueueBuilder (SPEC_V4.md Teil 2.7, UT-02).
 */
export function buildSessionQueue(params: {
  candidates: readonly QueueChunkCandidate[];
  budgetMinutes: 2 | 5 | 10;
  nowUtc: number;
  targetRetention: number;
  includeWarmUp: boolean;
}): SessionQueueResult {
  const budgetSeconds = params.budgetMinutes * 60;
  let usedSeconds = 0;
  const tasks: PlannedSessionTask[] = [];

  const canFit = (sec: number) => usedSeconds + sec <= budgetSeconds;

  // (1) Daily Brain Warm-Up (30s)
  if (params.includeWarmUp && canFit(30)) {
    tasks.push({
      id: "warmup_daily",
      kind: "brain_warmup",
      title: "Tägliches Brain Warm-Up",
      estimatedSeconds: 30,
      chunkIds: [],
      conceptId: "warmup",
      priorityReason: "Ruhiges Einstimmen (überspringbar)",
    });
    usedSeconds += 30;
  }

  // Partition candidates
  const dueLearningSteps = params.candidates.filter(
    (c) =>
      c.progress.lifecycleState === "IN_SRS" &&
      c.progress.learningStepIndex === 0 &&
      (c.progress.nextReviewUtc ?? 0) <= params.nowUtc
  );

  const dueSrs = params.candidates
    .filter(
      (c) =>
        c.progress.lifecycleState === "IN_SRS" &&
        c.progress.learningStepIndex >= 1 &&
        (c.progress.nextReviewUtc ?? 0) <= params.nowUtc
    )
    .map((c) => {
      const elapsedDays =
        c.progress.lastReviewUtc === null
          ? 0
          : Math.max(0, (params.nowUtc - c.progress.lastReviewUtc) / 86400);
      const r = retrievability(elapsedDays, Math.max(0.01, c.progress.fsrsStability));
      return { candidate: c, r };
    });

  // Two-tier backlog prioritization (SPEC_V4.md Teil 2.7)
  const rescueTier = dueSrs
    .filter((item) => item.r >= 0.7 && item.r <= params.targetRetention)
    .sort(
      (a, b) =>
        Math.abs(params.targetRetention - a.r) -
        Math.abs(params.targetRetention - b.r)
    );
  const criticalTier = dueSrs
    .filter((item) => item.r < 0.7)
    .sort(
      (a, b) => b.candidate.progress.fsrsStability - a.candidate.progress.fsrsStability
    );
  const remainingDue = dueSrs
    .filter((item) => item.r > params.targetRetention)
    .sort((a, b) => a.r - b.r);

  const orderedDueRaw = [...rescueTier, ...criticalTier, ...remainingDue];

  // Interleaving: prevent > 2 cards from the same concept consecutively
  const interleavedDue: typeof orderedDueRaw = [];
  const pool = [...orderedDueRaw];
  while (pool.length > 0) {
    const len = interleavedDue.length;
    const blockedConcept =
      len >= 2 &&
      interleavedDue[len - 1].candidate.conceptId ===
        interleavedDue[len - 2].candidate.conceptId
        ? interleavedDue[len - 1].candidate.conceptId
        : null;

    const idx = blockedConcept
      ? pool.findIndex((item) => item.candidate.conceptId !== blockedConcept)
      : 0;
    const pickIdx = idx === -1 ? 0 : idx;
    interleavedDue.push(pool.splice(pickIdx, 1)[0]);
  }

  const overdueVolumeSeconds = dueSrs.length * 40;
  const backlogProtected = overdueVolumeSeconds > 2 * budgetSeconds;

  // (2) Due 10-Min Learning Steps (40s each)
  for (const c of dueLearningSteps) {
    if (!canFit(40)) break;
    tasks.push({
      id: `learn_${c.chunkId}`,
      kind: "cloze_builder",
      title: `10-Min-Festigung: ${c.title}`,
      estimatedSeconds: 40,
      chunkIds: [c.chunkId],
      conceptId: c.conceptId,
      priorityReason: "Fälliger 10-Min-Learning-Step",
    });
    usedSeconds += 40;
  }

  // (3) Due SRS: bundle 6 compatible chunks into 1 deep_match_memory (105s) if budget permits
  const consumedInMemory = new Set<string>();
  const memoryEligible = interleavedDue.filter(
    (item) => item.candidate.hasMemoryPairs
  );
  if (memoryEligible.length >= 6 && canFit(105)) {
    const six = memoryEligible.slice(0, 6);
    for (const item of six) consumedInMemory.add(item.candidate.chunkId);
    tasks.push({
      id: `memory_${six.map((s) => s.candidate.chunkId).join("_").slice(0, 24)}`,
      kind: "deep_match_memory",
      title: "Deep Match Memory (6 Paare + Transfer)",
      estimatedSeconds: 105,
      chunkIds: six.map((s) => s.candidate.chunkId),
      conceptId: six[0].candidate.conceptId,
      priorityReason: "6 fällige Chunks gebündelt (Einzel-Chunk-Wertung)",
    });
    usedSeconds += 105;
  }

  // Remaining individual due SRS cards (40s each)
  const remainingSingleDue = interleavedDue.filter(
    (item) => !consumedInMemory.has(item.candidate.chunkId)
  );
  for (const item of remainingSingleDue) {
    if (!canFit(40)) break;
    const isSorter = item.candidate.supportsConceptSorter;
    tasks.push({
      id: `srs_${item.candidate.chunkId}`,
      kind: isSorter ? "concept_sorter" : "cloze_builder",
      title: item.candidate.title,
      estimatedSeconds: 40,
      chunkIds: [item.candidate.chunkId],
      conceptId: item.candidate.conceptId,
      priorityReason:
        item.r >= 0.7
          ? `Rettungsfenster (R=${Math.round(item.r * 100)}%)`
          : `Überfällig (S=${item.candidate.progress.fsrsStability.toFixed(1)}d)`,
    });
    usedSeconds += 40;
  }

  // (4) Max 1 LEECH_PAUSED rehab (65s)
  const leechCandidate = params.candidates.find(
    (c) => c.progress.lifecycleState === "LEECH_PAUSED"
  );
  if (leechCandidate && canFit(65)) {
    tasks.push({
      id: `leech_${leechCandidate.chunkId}`,
      kind: "leech_rehab",
      title: `Geschichten-Werkstatt: ${leechCandidate.title}`,
      estimatedSeconds: 65,
      chunkIds: [leechCandidate.chunkId],
      conceptId: leechCandidate.conceptId,
      priorityReason: "Leech-Rehabilitation (≥ 2 Sinneskanäle)",
    });
    usedSeconds += 65;
  }

  // (5) New INTRODUCED chunks (85s) ONLY if no heavy backlog
  let newChunksPlanned = 0;
  if (!backlogProtected) {
    const newCandidates = params.candidates.filter(
      (c) => c.progress.lifecycleState === "INTRODUCED"
    );
    for (const c of newCandidates) {
      if (!canFit(85)) break;
      tasks.push({
        id: `new_${c.chunkId}`,
        kind: "connection_smith",
        title: `Neu verstehen: ${c.title}`,
        estimatedSeconds: 85,
        chunkIds: [c.chunkId],
        conceptId: c.conceptId,
        priorityReason: "Verbindungs-Schmied (Generation Effect)",
      });
      usedSeconds += 85;
      newChunksPlanned += 1;
    }
  }

  return {
    budgetSeconds,
    usedSeconds,
    overdueVolumeSeconds,
    backlogProtected,
    newChunksPlanned,
    tasks,
  };
}
