"use client";

import { useEffect, useMemo, useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import {
  AlertCircle,
  ArrowRight,
  Check,
  CheckCircle2,
  X,
} from "lucide-react";
import {
  canRevealConnectionExamples,
  evaluateTextAnswer,
  scoreDeepMatchMemoryRound,
  selectMemoryTransferChunk,
  type TextEvaluationResult,
} from "@/lib/evaluator";
import type {
  ConfidenceLevel,
  FsrsRating,
  ReviewEvent,
  UserProgressState,
} from "@/lib/fsrs6";
import {
  MICRO_CHUNKS,
  type MicroChunk,
  type SensoryChannel,
} from "@/lib/seedData";
import type { PlannedSessionTask } from "@/lib/session";
import type { SensoryMode } from "./ZoneAFocusViews";

const SENSORY_CHANNEL_LABELS: Record<SensoryChannel, string> = {
  movement: "Bewegung",
  visual: "Visuell",
  sound: "Klang",
  smell: "Geruch",
  taste: "Geschmack",
  touch: "Tastsinn",
};

const ALL_CHANNELS: SensoryChannel[] = [
  "movement",
  "visual",
  "sound",
  "smell",
  "taste",
  "touch",
];

function ConfidenceBetBar({
  value,
  onChange,
}: {
  value: ConfidenceLevel;
  onChange: (level: ConfidenceLevel) => void;
}) {
  const options: { level: ConfidenceLevel; label: string }[] = [
    { level: 1, label: "Geraten" },
    { level: 2, label: "Unsicher" },
    { level: 3, label: "Sicher" },
  ];
  return (
    <div>
      <div className="text-xs font-medium text-slate-600 dark:text-slate-400 mb-2">
        Wie sicher bist du vor dem Prüfen? (Konfidenz-Wette)
      </div>
      <div
        className="grid grid-cols-3 gap-2"
        role="group"
        aria-label="Konfidenz einschätzen"
      >
        {options.map((opt) => {
          const selected = value === opt.level;
          return (
            <button
              key={opt.level}
              type="button"
              onClick={() => onChange(opt.level)}
              aria-pressed={selected}
              className={`min-h-[48px] px-3 py-2.5 rounded-xl text-sm font-medium border transition-colors cursor-pointer ${
                selected
                  ? "bg-blue-700 text-white border-blue-700 dark:bg-blue-600 dark:border-blue-600"
                  : "border-slate-300 dark:border-slate-700 text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800"
              }`}
            >
              {opt.label}
            </button>
          );
        })}
      </div>
    </div>
  );
}

function ConnectionSmithTask({
  chunk,
  sensoryMode,
  onComplete,
}: {
  chunk: MicroChunk;
  sensoryMode: SensoryMode;
  onComplete: (event: ReviewEvent, savedKeyword: string) => void;
}) {
  const [userInput, setUserInput] = useState("");
  const [elapsedMs, setElapsedMs] = useState(0);
  const [selectedBridge, setSelectedBridge] = useState<string | null>(null);

  useEffect(() => {
    const id = window.setInterval(() => {
      setElapsedMs((prev) => prev + 250);
    }, 250);
    return () => window.clearInterval(id);
  }, []);

  const examplesUnlocked = canRevealConnectionExamples(userInput, elapsedMs);
  const remainingSec = Math.max(0, Math.ceil((20000 - elapsedMs) / 1000));

  const submitConnection = () => {
    const chosen =
      selectedBridge ?? (userInput.trim().length >= 3 ? userInput.trim() : "");
    if (!chosen) return;
    const nowUtc = Math.floor(Date.now() / 1000);
    onComplete(
      {
        eventId: `ev_${nowUtc}_${Math.random().toString(36).slice(2, 8)}`,
        chunkId: chunk.chunkId,
        deviceId: "web_local",
        phase: "comprehension",
        outcome: "passed",
        fsrsRating: null,
        elaborationTimeMs: elapsedMs,
        paramSetId: "fsrs6_default_v1",
        rawTimestampUtc: nowUtc,
        timestampUtc: nowUtc,
      },
      chosen
    );
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="text-xs text-slate-500 dark:text-slate-400">
          Verbindungs-Schmied · Neu verstehen
        </div>
        <h2 className="font-display text-2xl font-semibold text-slate-900 dark:text-slate-50 mt-1">
          {chunk.title}
        </h2>
        <p className="text-sm text-slate-700 dark:text-slate-300 mt-2 leading-relaxed">
          {chunk.explanationMd}
        </p>
        <p className="text-sm text-slate-500 dark:text-slate-400 mt-2 italic">
          {chunk.contextMd}
        </p>
      </div>

      {/* Multisensory Cue tailored to Active vs Commute */}
      <div className="rounded-xl bg-slate-50 dark:bg-slate-800/70 p-4 border border-slate-200/70 dark:border-slate-700/60">
        <div className="text-xs font-medium text-slate-600 dark:text-slate-300">
          Multisensorik-Impuls ({sensoryMode === "active" ? "Aktiv" : "Unterwegs"})
        </div>
        <p className="text-sm text-slate-800 dark:text-slate-200 mt-1">
          {sensoryMode === "active"
            ? chunk.sensoryCues[0]?.activePromptMd
            : chunk.sensoryCues[0]?.commutePromptMd}
        </p>
      </div>

      {/* Phase 1: Generation Effect Input */}
      <div>
        <label
          htmlFor="connection-smith-input"
          className="block text-sm font-medium text-slate-800 dark:text-slate-200 mb-2"
        >
          Deine eigene Eselsbrücke oder Assoziation
        </label>
        <input
          id="connection-smith-input"
          type="text"
          value={userInput}
          onChange={(e) => {
            setUserInput(e.target.value);
            if (e.target.value.trim().length >= 3) {
              setSelectedBridge(null);
            }
          }}
          placeholder="Mindestens 3 Zeichen eintippen (z. B. ein eigenes Bild)…"
          className="w-full min-h-[48px] px-4 py-3 rounded-xl border border-slate-300 dark:border-slate-700 bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-100 text-sm focus:outline-none focus:ring-2 focus:ring-blue-600"
        />
        <div className="mt-2 text-xs text-slate-500 dark:text-slate-400 font-mono tabular-nums">
          {examplesUnlocked
            ? "Kuratierte Beispiele freigeschaltet."
            : `Denkzeit-Schutz: Beispiele öffnen in ${remainingSec} s oder ab 3 Zeichen Eingabe.`}
        </div>
      </div>

      {/* Phase 2: Curated Examples */}
      {examplesUnlocked && (
        <div className="space-y-2.5">
          <div className="text-xs font-medium text-slate-600 dark:text-slate-400">
            Oder wähle eine kuratierte Brücke:
          </div>
          {chunk.exampleConnections.map((ex) => {
            const isSelected = selectedBridge === ex.keyword;
            return (
              <button
                key={ex.keyword}
                type="button"
                onClick={() => setSelectedBridge(ex.keyword)}
                aria-pressed={isSelected}
                className={`w-full text-left p-4 rounded-xl border transition-colors cursor-pointer ${
                  isSelected
                    ? "border-blue-700 bg-blue-50/70 dark:bg-blue-950/40 dark:border-blue-500"
                    : "border-slate-200 dark:border-slate-800 hover:bg-slate-50 dark:hover:bg-slate-800/60"
                }`}
              >
                <div className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                  {ex.keyword}
                </div>
                <div className="text-xs text-slate-600 dark:text-slate-400 mt-1">
                  {ex.bridgeMd}
                </div>
              </button>
            );
          })}
        </div>
      )}

      <div className="pt-2 flex justify-end">
        <button
          type="button"
          disabled={!selectedBridge && userInput.trim().length < 3}
          onClick={submitConnection}
          className="inline-flex items-center gap-2 min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 disabled:opacity-40 disabled:cursor-not-allowed text-white text-sm font-medium transition-colors cursor-pointer"
        >
          Verbindung sichern &amp; in 10-Min-Schritt legen
          <ArrowRight className="w-4 h-4" aria-hidden="true" />
        </button>
      </div>
    </div>
  );
}

function ClozeBuilderTask({
  chunk,
  isLearningStep,
  onComplete,
}: {
  chunk: MicroChunk;
  isLearningStep: boolean;
  onComplete: (event: ReviewEvent, passed: boolean) => void;
}) {
  const [answer, setAnswer] = useState("");
  const [confidence, setConfidence] = useState<ConfidenceLevel>(2);
  const [result, setResult] = useState<TextEvaluationResult | null>(null);
  const [startMs] = useState<number>(() => Date.now());

  const handleEvaluate = (overrideInput?: string) => {
    const text = overrideInput ?? answer;
    if (!text.trim()) return;
    const elapsed = Date.now() - startMs;
    const evalRes = evaluateTextAnswer({
      userInput: text,
      expectedAnswer: chunk.expectedAnswer,
      strictMinimalPairs: chunk.strictMinimalPairs,
      confidence,
      responseTimeMs: elapsed,
    });
    setResult(evalRes);
  };

  const handleContinue = () => {
    if (!result) return;
    const nowUtc = Math.floor(Date.now() / 1000);
    onComplete(
      {
        eventId: `ev_${nowUtc}_${Math.random().toString(36).slice(2, 8)}`,
        chunkId: chunk.chunkId,
        deviceId: "web_local",
        phase: "srs_recall",
        outcome: result.isPassed ? "passed" : "failed",
        fsrsRating: result.rating,
        confidenceLevel: confidence,
        elaborationTimeMs: Date.now() - startMs,
        paramSetId: "fsrs6_default_v1",
        rawTimestampUtc: nowUtc,
        timestampUtc: nowUtc,
      },
      result.isPassed
    );
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="text-xs text-slate-500 dark:text-slate-400">
          {isLearningStep ? "10-Min-Festigung (Wortbank)" : "Freier Abruf (Cloze Builder)"}
          <span className="mx-1.5" aria-hidden="true">·</span>
          <span>Sprachsensible Minimalpaar-Prüfung</span>
        </div>
        <h2 className="font-display text-xl sm:text-2xl font-semibold text-slate-900 dark:text-slate-50 mt-2 leading-snug">
          {chunk.clozePromptMd}
        </h2>
      </div>

      {!result && (
        <>
          <ConfidenceBetBar value={confidence} onChange={setConfidence} />

          {isLearningStep ? (
            <div className="grid grid-cols-2 gap-3">
              {chunk.wordBank.map((word) => (
                <button
                  key={word}
                  type="button"
                  onClick={() => {
                    setAnswer(word);
                    handleEvaluate(word);
                  }}
                  className="min-h-[48px] px-4 py-3 rounded-xl border border-slate-300 dark:border-slate-700 text-slate-900 dark:text-slate-100 hover:bg-slate-50 dark:hover:bg-slate-800 text-sm font-medium transition-colors cursor-pointer"
                >
                  {word}
                </button>
              ))}
            </div>
          ) : (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                handleEvaluate();
              }}
              className="space-y-4"
            >
              <div>
                <label
                  htmlFor="cloze-answer-input"
                  className="block text-xs font-medium text-slate-600 dark:text-slate-400 mb-1.5"
                >
                  Antwort eingeben (Akzente &amp; Artikel beachten)
                </label>
                <input
                  id="cloze-answer-input"
                  type="text"
                  value={answer}
                  onChange={(e) => setAnswer(e.target.value)}
                  autoComplete="off"
                  placeholder="Spanische Lösung eingeben…"
                  className="w-full min-h-[48px] px-4 py-3 rounded-xl border border-slate-300 dark:border-slate-700 bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-100 text-base focus:outline-none focus:ring-2 focus:ring-blue-600"
                />
              </div>
              <div className="flex justify-end">
                <button
                  type="submit"
                  disabled={!answer.trim()}
                  className="inline-flex items-center gap-2 min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 disabled:opacity-40 text-white text-sm font-medium transition-colors cursor-pointer"
                >
                  Antwort prüfen
                </button>
              </div>
            </form>
          )}
        </>
      )}

      {result && (
        <div
          role="status"
          aria-live="polite"
          className={`rounded-2xl p-5 border ${
            result.isPassed
              ? "bg-emerald-50/70 dark:bg-emerald-950/30 border-emerald-200 dark:border-emerald-900"
              : "bg-amber-50/80 dark:bg-amber-950/30 border-amber-200 dark:border-amber-900"
          }`}
        >
          <div className="flex items-start gap-3">
            {result.isPassed ? (
              <CheckCircle2
                className="w-5 h-5 text-emerald-700 dark:text-emerald-400 shrink-0 mt-0.5"
                aria-hidden="true"
              />
            ) : (
              <AlertCircle
                className="w-5 h-5 text-amber-700 dark:text-amber-400 shrink-0 mt-0.5"
                aria-hidden="true"
              />
            )}
            <div className="space-y-1.5">
              <div className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                {result.kind === "minimal_pair_collision"
                  ? "Minimalpaar-Verwechslung · FSRS-Wertung: Nochmal (1)"
                  : result.rating === 4
                  ? "Exakt & sicher · FSRS-Wertung: Einfach (4)"
                  : result.rating === 3
                  ? "Richtig · FSRS-Wertung: Gut (3)"
                  : result.rating === 2
                  ? "Mit kleinem Hinweis · FSRS-Wertung: Schwer (2)"
                  : "Noch nicht gefestigt · FSRS-Wertung: Nochmal (1)"}
              </div>
              <p className="text-sm text-slate-700 dark:text-slate-300 leading-relaxed">
                {result.feedbackMd}
              </p>
            </div>
          </div>

          <div className="mt-5 flex justify-end">
            <button
              type="button"
              onClick={handleContinue}
              className="inline-flex items-center gap-2 min-h-[48px] px-6 py-2.5 rounded-xl bg-slate-900 hover:bg-slate-800 dark:bg-slate-100 dark:hover:bg-slate-200 text-white dark:text-slate-900 text-sm font-medium transition-colors cursor-pointer"
            >
              Weiter
              <ArrowRight className="w-4 h-4" aria-hidden="true" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

interface MemoryTile {
  tileId: string;
  chunkId: string;
  side: "front" | "back";
  text: string;
  mismatchRuleMd: string;
}

function DeepMatchMemoryTask({
  chunkIds,
  progressMap,
  onComplete,
}: {
  chunkIds: string[];
  progressMap: Record<string, UserProgressState>;
  onComplete: (events: ReviewEvent[]) => void;
}) {
  const chunks = useMemo(
    () =>
      chunkIds
        .map((id) => MICRO_CHUNKS.find((c) => c.chunkId === id))
        .filter((c): c is MicroChunk => Boolean(c))
        .slice(0, 6),
    [chunkIds]
  );

  // Deterministic interleaving (no Math.random SSR/hydration mismatch)
  const tiles = useMemo<MemoryTile[]>(() => {
    const fronts: MemoryTile[] = chunks.map((c) => ({
      tileId: `${c.chunkId}_f`,
      chunkId: c.chunkId,
      side: "front",
      text: c.memoryPair.frontMd,
      mismatchRuleMd: c.memoryPair.mismatchRuleMd,
    }));
    const backs: MemoryTile[] = [...chunks].reverse().map((c) => ({
      tileId: `${c.chunkId}_b`,
      chunkId: c.chunkId,
      side: "back",
      text: c.memoryPair.backMd,
      mismatchRuleMd: c.memoryPair.mismatchRuleMd,
    }));
    const interleaved: MemoryTile[] = [];
    for (let i = 0; i < fronts.length; i++) {
      interleaved.push(fronts[i]);
      if (backs[i]) interleaved.push(backs[i]);
    }
    return interleaved;
  }, [chunks]);

  const [matchedChunkIds, setMatchedChunkIds] = useState<string[]>([]);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [mistakesByChunk, setMistakesByChunk] = useState<Record<string, number>>({});
  const [mismatchBanner, setMismatchBanner] = useState<string | null>(null);
  const [transferInput, setTransferInput] = useState("");
  const [transferConfidence, setTransferConfidence] = useState<ConfidenceLevel>(2);
  const [transferResult, setTransferResult] = useState<TextEvaluationResult | null>(null);

  const allMatched = matchedChunkIds.length === chunks.length;

  const transferChunk = useMemo(() => {
    const stabilities: Record<string, number> = {};
    for (const c of chunks) {
      stabilities[c.chunkId] = progressMap[c.chunkId]?.fsrsStability ?? 0;
    }
    const chosenId = selectMemoryTransferChunk(
      chunks.map((c) => c.chunkId),
      mistakesByChunk,
      stabilities
    );
    return chunks.find((c) => c.chunkId === chosenId) ?? chunks[0];
  }, [chunks, mistakesByChunk, progressMap]);

  const handleTileClick = (tile: MemoryTile) => {
    if (matchedChunkIds.includes(tile.chunkId)) return;
    if (selectedIds.includes(tile.tileId)) return;

    if (selectedIds.length === 0) {
      setSelectedIds([tile.tileId]);
      setMismatchBanner(null);
      return;
    }

    if (selectedIds.length === 1) {
      const firstTile = tiles.find((t) => t.tileId === selectedIds[0])!;
      if (firstTile.chunkId === tile.chunkId && firstTile.side !== tile.side) {
        setMatchedChunkIds((prev) => [...prev, tile.chunkId]);
        setSelectedIds([]);
        setMismatchBanner(null);
      } else {
        setSelectedIds([firstTile.tileId, tile.tileId]);
        setMistakesByChunk((prev) => ({
          ...prev,
          [firstTile.chunkId]: (prev[firstTile.chunkId] ?? 0) + 1,
          [tile.chunkId]: (prev[tile.chunkId] ?? 0) + 1,
        }));
        setMismatchBanner(firstTile.mismatchRuleMd);
        window.setTimeout(() => {
          setSelectedIds([]);
        }, 900);
      }
    }
  };

  const handleTransferCheck = () => {
    if (!transferInput.trim()) return;
    const res = evaluateTextAnswer({
      userInput: transferInput,
      expectedAnswer: transferChunk.expectedAnswer,
      strictMinimalPairs: transferChunk.strictMinimalPairs,
      confidence: transferConfidence,
      responseTimeMs: 3000,
    });
    setTransferResult(res);
  };

  const handleFinishMemory = () => {
    if (!transferResult) return;
    const nowUtc = Math.floor(Date.now() / 1000);
    const groupId = `mem_${nowUtc}`;
    const scores = scoreDeepMatchMemoryRound({
      chunkIds: chunks.map((c) => c.chunkId),
      mistakesByChunk,
      transferChunkId: transferChunk.chunkId,
      transferPassed: transferResult.isPassed,
      transferConfidence,
    });

    const events: ReviewEvent[] = scores.map((s, idx) => ({
      eventId: `${groupId}_${idx}_${s.chunkId}`,
      chunkId: s.chunkId,
      sessionGroupId: groupId,
      deviceId: "web_local",
      phase: "srs_recall",
      outcome: s.rating >= 2 ? "passed" : "failed",
      fsrsRating: s.rating,
      confidenceLevel: s.isTransferChunk ? transferConfidence : null,
      elaborationTimeMs: 0,
      paramSetId: "fsrs6_default_v1",
      rawTimestampUtc: nowUtc + idx,
      timestampUtc: nowUtc + idx,
    }));
    onComplete(events);
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="text-xs text-slate-500 dark:text-slate-400">
          Deep Match Memory (6 Paare) · Einzel-Chunk-Wertung ohne Kollektivstrafe
        </div>
        <h2 className="font-display text-xl font-semibold text-slate-900 dark:text-slate-50 mt-1">
          {allMatched
            ? "Abschluss-Transferfrage (schwächster Chunk)"
            : `Finde die 6 zusammengehörigen Paare (${matchedChunkIds.length}/6)`}
        </h2>
      </div>

      {mismatchBanner && !allMatched && (
        <div
          role="status"
          aria-live="polite"
          className="rounded-xl bg-amber-50 dark:bg-amber-950/30 border border-amber-200 dark:border-amber-900 p-3.5 text-sm text-amber-900 dark:text-amber-200"
        >
          {mismatchBanner}
        </div>
      )}

      {!allMatched ? (
        <div className="grid grid-cols-3 sm:grid-cols-4 gap-3">
          {tiles.map((tile) => {
            const isMatched = matchedChunkIds.includes(tile.chunkId);
            const isSelected = selectedIds.includes(tile.tileId);
            return (
              <button
                key={tile.tileId}
                type="button"
                disabled={isMatched}
                onClick={() => handleTileClick(tile)}
                aria-pressed={isSelected}
                className={`min-h-[84px] p-3 rounded-xl border text-left text-xs sm:text-sm font-medium transition-colors cursor-pointer ${
                  isMatched
                    ? "bg-emerald-50/70 dark:bg-emerald-950/20 border-emerald-200 dark:border-emerald-900 text-emerald-800 dark:text-emerald-300 opacity-70 cursor-default"
                    : isSelected
                    ? "bg-blue-700 text-white border-blue-700"
                    : "bg-white dark:bg-slate-950 border-slate-200 dark:border-slate-700 text-slate-900 dark:text-slate-100 hover:border-blue-400"
                }`}
              >
                {tile.text}
              </button>
            );
          })}
        </div>
      ) : (
        <div className="space-y-5">
          <p className="text-base font-medium text-slate-900 dark:text-slate-100">
            {transferChunk.clozePromptMd}
          </p>

          {!transferResult ? (
            <>
              <ConfidenceBetBar
                value={transferConfidence}
                onChange={setTransferConfidence}
              />
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  handleTransferCheck();
                }}
                className="space-y-4"
              >
                <input
                  type="text"
                  aria-label="Antwort auf die Transferfrage"
                  value={transferInput}
                  onChange={(e) => setTransferInput(e.target.value)}
                  placeholder="Freie Lösung eingeben…"
                  className="w-full min-h-[48px] px-4 py-3 rounded-xl border border-slate-300 dark:border-slate-700 bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-100 text-sm focus:outline-none focus:ring-2 focus:ring-blue-600"
                />
                <div className="flex justify-end">
                  <button
                    type="submit"
                    disabled={!transferInput.trim()}
                    className="min-h-[48px] px-6 py-2.5 rounded-xl bg-blue-700 hover:bg-blue-800 disabled:opacity-40 text-white text-sm font-medium cursor-pointer"
                  >
                    Transfer prüfen
                  </button>
                </div>
              </form>
            </>
          ) : (
            <div className="rounded-xl p-4 border border-slate-200 dark:border-slate-700 space-y-3">
              <div className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                {transferResult.feedbackMd}
              </div>
              <div className="flex justify-end">
                <button
                  type="button"
                  onClick={handleFinishMemory}
                  className="min-h-[48px] px-6 py-2.5 rounded-xl bg-slate-900 dark:bg-slate-100 text-white dark:text-slate-900 text-sm font-medium cursor-pointer"
                >
                  6 Einzel-Wertungen speichern
                </button>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

function ConceptSorterTask({
  chunk,
  onComplete,
}: {
  chunk: MicroChunk;
  onComplete: (event: ReviewEvent) => void;
}) {
  const examples = chunk.sorterExamples ?? [];
  const categories = ["Indefinido", "Imperfecto"];
  const [selectedId, setSelectedId] = useState<string | null>(
    examples[0]?.id ?? null
  );
  const [resolvedIds, setResolvedIds] = useState<string[]>([]);
  const [mistakes, setMistakes] = useState(0);
  const [feedback, setFeedback] = useState<string | null>(null);

  const remaining = examples.filter((e) => !resolvedIds.includes(e.id));
  const activeItem = remaining.find((e) => e.id === selectedId) ?? remaining[0];

  const handleAssign = (category: string) => {
    if (!activeItem) return;
    if (activeItem.correctCategory === category) {
      const nextResolved = [...resolvedIds, activeItem.id];
      setResolvedIds(nextResolved);
      setFeedback(`Richtig zugeordnet: ${category}.`);
      const nextRem = examples.filter((e) => !nextResolved.includes(e.id));
      setSelectedId(nextRem[0]?.id ?? null);
    } else {
      setMistakes((m) => m + 1);
      setFeedback(activeItem.whyWrongMd);
    }
  };

  const handleFinish = () => {
    const nowUtc = Math.floor(Date.now() / 1000);
    const rating: FsrsRating = mistakes === 0 ? 3 : mistakes === 1 ? 2 : 1;
    onComplete({
      eventId: `ev_${nowUtc}_${Math.random().toString(36).slice(2, 8)}`,
      chunkId: chunk.chunkId,
      deviceId: "web_local",
      phase: "srs_recall",
      outcome: rating >= 2 ? "passed" : "failed",
      fsrsRating: rating,
      elaborationTimeMs: 0,
      paramSetId: "fsrs6_default_v1",
      rawTimestampUtc: nowUtc,
      timestampUtc: nowUtc,
    });
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="text-xs text-slate-500 dark:text-slate-400">
          Concept Sorter (1-Tap, drag-frei) · Interleaving
        </div>
        <h2 className="font-display text-xl font-semibold text-slate-900 dark:text-slate-50 mt-1">
          Ordne die Sätze der passenden Zeitform zu ({resolvedIds.length}/{examples.length})
        </h2>
      </div>

      {feedback && (
        <div
          role="status"
          aria-live="polite"
          className="rounded-xl bg-slate-50 dark:bg-slate-800/80 border border-slate-200 dark:border-slate-700 p-3.5 text-sm text-slate-800 dark:text-slate-200"
        >
          {feedback}
        </div>
      )}

      {remaining.length > 0 ? (
        <div className="space-y-4">
          <div className="space-y-2">
            {remaining.map((ex) => {
              const isSelected = activeItem?.id === ex.id;
              return (
                <button
                  key={ex.id}
                  type="button"
                  onClick={() => setSelectedId(ex.id)}
                  aria-pressed={isSelected}
                  className={`w-full text-left min-h-[48px] px-4 py-3 rounded-xl border text-sm transition-colors cursor-pointer ${
                    isSelected
                      ? "border-blue-700 bg-blue-50/70 dark:bg-blue-950/40 text-slate-900 dark:text-slate-100 font-medium"
                      : "border-slate-200 dark:border-slate-800 text-slate-700 dark:text-slate-300"
                  }`}
                >
                  {ex.textMd}
                </button>
              );
            })}
          </div>

          <div className="grid grid-cols-2 gap-3 pt-2">
            {categories.map((cat) => (
              <button
                key={cat}
                type="button"
                onClick={() => handleAssign(cat)}
                className="min-h-[48px] px-4 py-3 rounded-xl bg-slate-900 hover:bg-slate-800 dark:bg-slate-100 dark:hover:bg-slate-200 text-white dark:text-slate-900 text-sm font-medium cursor-pointer"
              >
                → {cat}
              </button>
            ))}
          </div>
        </div>
      ) : (
        <div className="flex justify-end">
          <button
            type="button"
            onClick={handleFinish}
            className="min-h-[48px] px-6 py-2.5 rounded-xl bg-blue-700 hover:bg-blue-800 text-white text-sm font-medium cursor-pointer"
          >
            Sortierung abschließen
          </button>
        </div>
      )}
    </div>
  );
}

function LeechStoryWorkshopTask({
  chunk,
  savedKeyword,
  onComplete,
}: {
  chunk: MicroChunk;
  savedKeyword: string;
  onComplete: (event: ReviewEvent, storyMd: string, channels: SensoryChannel[]) => void;
}) {
  const [selectedChannels, setSelectedChannels] = useState<SensoryChannel[]>([]);
  const [storyMd, setStoryMd] = useState("");

  const toggleChannel = (ch: SensoryChannel) => {
    setSelectedChannels((prev) =>
      prev.includes(ch) ? prev.filter((c) => c !== ch) : [...prev, ch]
    );
  };

  const canSubmit = selectedChannels.length >= 2 && storyMd.trim().length >= 12;

  const handleRehabSubmit = () => {
    if (!canSubmit) return;
    const nowUtc = Math.floor(Date.now() / 1000);
    onComplete(
      {
        eventId: `rehab_${nowUtc}_${Math.random().toString(36).slice(2, 8)}`,
        chunkId: chunk.chunkId,
        deviceId: "web_local",
        phase: "leech_rehab",
        outcome: "passed",
        fsrsRating: null,
        elaborationTimeMs: 0,
        paramSetId: "fsrs6_default_v1",
        rawTimestampUtc: nowUtc,
        timestampUtc: nowUtc,
      },
      storyMd.trim(),
      selectedChannels
    );
  };

  return (
    <div className="space-y-6">
      <div>
        <div className="text-xs text-amber-700 dark:text-amber-400 font-medium">
          Leech-Geschichten-Werkstatt (S-10) · Rehabilitation
        </div>
        <h2 className="font-display text-2xl font-semibold text-slate-900 dark:text-slate-50 mt-1">
          {chunk.title}
        </h2>
        <p className="text-sm text-slate-600 dark:text-slate-400 mt-2">
          Gespeichertes Schlüsselwort:{" "}
          <strong className="text-slate-900 dark:text-slate-100">
            {savedKeyword || chunk.exampleConnections[0]?.keyword}
          </strong>
          . Verknüpfe den Begriff mit einer konkreten Alltagsszene und wähle
          mindestens 2 Sinneskanäle.
        </p>
      </div>

      <div>
        <div className="text-xs font-medium text-slate-600 dark:text-slate-400 mb-2">
          Sinneskanäle wählen ({selectedChannels.length}/2 Pflicht)
        </div>
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
          {ALL_CHANNELS.map((ch) => {
            const active = selectedChannels.includes(ch);
            return (
              <button
                key={ch}
                type="button"
                onClick={() => toggleChannel(ch)}
                aria-pressed={active}
                className={`min-h-[48px] px-3 py-2 rounded-xl border text-sm font-medium transition-colors cursor-pointer ${
                  active
                    ? "bg-blue-700 text-white border-blue-700"
                    : "border-slate-300 dark:border-slate-700 text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800"
                }`}
              >
                {SENSORY_CHANNEL_LABELS[ch]}
              </button>
            );
          })}
        </div>
      </div>

      <div>
        <label
          htmlFor="leech-story-textarea"
          className="block text-sm font-medium text-slate-800 dark:text-slate-200 mb-2"
        >
          Deine konkrete Mini-Geschichte (mind. 12 Zeichen)
        </label>
        <textarea
          id="leech-story-textarea"
          rows={3}
          value={storyMd}
          onChange={(e) => setStoryMd(e.target.value)}
          placeholder="Beispiel: Ich zeichne eine große blaue Welle über das ñ auf dem Jahreskalender 2026…"
          className="w-full p-4 rounded-xl border border-slate-300 dark:border-slate-700 bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-100 text-sm focus:outline-none focus:ring-2 focus:ring-blue-600"
        />
      </div>

      <div className="flex justify-end">
        <button
          type="button"
          disabled={!canSubmit}
          onClick={handleRehabSubmit}
          className="inline-flex items-center gap-2 min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 disabled:opacity-40 text-white text-sm font-medium cursor-pointer"
        >
          <Check className="w-4 h-4" aria-hidden="true" />
          Karte rehabilitieren (zurück ins SRS)
        </button>
      </div>
    </div>
  );
}

export function ZoneBFocusSession({
  tasks,
  sensoryMode,
  progressMap,
  savedKeywords,
  onRecordEvents,
  onSaveKeyword,
  onExit,
}: {
  tasks: PlannedSessionTask[];
  sensoryMode: SensoryMode;
  progressMap: Record<string, UserProgressState>;
  savedKeywords: Record<string, string>;
  onRecordEvents: (events: ReviewEvent[]) => void;
  onSaveKeyword: (chunkId: string, keyword: string) => void;
  onExit: () => void;
}) {
  const [stepIdx, setStepIdx] = useState(0);
  const [completedEventsCount, setCompletedEventsCount] = useState(0);
  const [passedCount, setPassedCount] = useState(0);

  const isSummary = stepIdx >= tasks.length;
  const currentTask = tasks[stepIdx];
  const progressRatio =
    tasks.length > 0 ? Math.min(1, stepIdx / tasks.length) : 1;

  const advance = () => setStepIdx((i) => i + 1);

  return (
    <div
      data-testid="zone-b-focus-container"
      className="min-h-screen bg-[#F8FAFC] dark:bg-[#0B1120] flex flex-col"
    >
      {/* Zone B Minimal Top Bar: ONLY [X] Close + Quiet LinearProgressIndicator */}
      <div className="w-full max-w-[640px] mx-auto px-4 pt-6 pb-4">
        <div className="flex items-center justify-between gap-4 mb-3">
          <button
            type="button"
            onClick={onExit}
            aria-label="Session pausieren und verlassen"
            className="inline-flex items-center justify-center min-w-[48px] min-h-[48px] rounded-xl text-slate-700 dark:text-slate-300 hover:bg-slate-200/70 dark:hover:bg-slate-800 transition-colors cursor-pointer"
          >
            <X className="w-5 h-5" aria-hidden="true" />
          </button>
          <span className="text-xs text-slate-500 dark:text-slate-400">
            Jede bisherige Antwort ist bereits gespeichert
          </span>
          <span className="font-mono text-xs text-slate-500 dark:text-slate-400 tabular-nums">
            {Math.min(stepIdx + 1, tasks.length)} / {tasks.length}
          </span>
        </div>

        <div
          className="h-1.5 w-full rounded-full bg-slate-200 dark:bg-slate-800 overflow-hidden"
          role="progressbar"
          aria-valuenow={Math.round(progressRatio * 100)}
          aria-valuemin={0}
          aria-valuemax={100}
        >
          <div
            className="h-full bg-blue-700 dark:bg-blue-500 transition-all duration-200"
            style={{ width: `${progressRatio * 100}%` }}
          />
        </div>
      </div>

      {/* Centered Single-Focus Card (maxWidth: 640dp) */}
      <main className="flex-1 flex items-start sm:items-center justify-center px-4 py-6">
        <div className="w-full max-w-[640px]">
          <AnimatePresence mode="wait">
            <motion.div
              key={isSummary ? "summary" : currentTask?.id ?? "done"}
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.16 }}
              className="rounded-[28px] bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 sm:p-8 shadow-sm"
            >
              {isSummary ? (
                <div className="space-y-6">
                  <div>
                    <div className="text-xs text-slate-500 dark:text-slate-400">
                      Ruhiger Abschlussbericht (S-11)
                    </div>
                    <h1 className="font-display text-2xl font-semibold text-slate-900 dark:text-slate-50 mt-1">
                      Fokus-Einheit abgeschlossen.
                    </h1>
                    <p className="text-sm text-slate-600 dark:text-slate-400 mt-2">
                      Alle neuen FSRS-6-Intervalle und Eselsbrücken wurden deterministisch
                      gesichert. Gönn deinem Gedächtnis jetzt eine ruhige Pause.
                    </p>
                  </div>

                  <dl className="grid grid-cols-2 gap-4 py-4 border-y border-slate-100 dark:border-slate-800">
                    <div>
                      <dt className="text-xs text-slate-500 dark:text-slate-400">
                        Gespeicherte Events
                      </dt>
                      <dd className="font-mono text-2xl font-semibold text-slate-900 dark:text-slate-100 tabular-nums mt-1">
                        {completedEventsCount}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-xs text-slate-500 dark:text-slate-400">
                        Erfolgreich gefestigt
                      </dt>
                      <dd className="font-mono text-2xl font-semibold text-emerald-700 dark:text-emerald-400 tabular-nums mt-1">
                        {passedCount}
                      </dd>
                    </div>
                  </dl>

                  <div className="flex justify-end">
                    <button
                      type="button"
                      onClick={onExit}
                      className="min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 text-white text-sm font-medium cursor-pointer"
                    >
                      Zurück zur Übersicht
                    </button>
                  </div>
                </div>
              ) : currentTask.kind === "brain_warmup" ? (
                <div className="space-y-6">
                  <div>
                    <div className="text-xs text-slate-500 dark:text-slate-400">
                      Tägliches Brain Warm-Up (S-08) · 30 Sekunden
                    </div>
                    <h1 className="font-display text-2xl font-semibold text-slate-900 dark:text-slate-50 mt-2">
                      Kurz ankommen, bevor der Abruf startet.
                    </h1>
                    <p className="text-sm text-slate-600 dark:text-slate-400 mt-3 leading-relaxed">
                      Atme zweimal ruhig ein und aus. Rufe dir kurz ins Bewusstsein,
                      dass Fehler beim Abrufen kein Makel sind, sondern die beste
                      Vorbereitung für langfristiges Behalten.
                    </p>
                  </div>

                  <div className="flex justify-end pt-2">
                    <button
                      type="button"
                      onClick={advance}
                      className="inline-flex items-center gap-2 min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 text-white text-sm font-medium transition-colors cursor-pointer"
                    >
                      Direkt zum Lernen
                      <ArrowRight className="w-4 h-4" aria-hidden="true" />
                    </button>
                  </div>
                </div>
              ) : currentTask.kind === "connection_smith" ? (
                <ConnectionSmithTask
                  chunk={
                    MICRO_CHUNKS.find((c) => c.chunkId === currentTask.chunkIds[0])!
                  }
                  sensoryMode={sensoryMode}
                  onComplete={(ev, kw) => {
                    onSaveKeyword(ev.chunkId, kw);
                    onRecordEvents([ev]);
                    setCompletedEventsCount((c) => c + 1);
                    setPassedCount((c) => c + 1);
                    advance();
                  }}
                />
              ) : currentTask.kind === "deep_match_memory" ? (
                <DeepMatchMemoryTask
                  chunkIds={currentTask.chunkIds}
                  progressMap={progressMap}
                  onComplete={(events) => {
                    onRecordEvents(events);
                    setCompletedEventsCount((c) => c + events.length);
                    setPassedCount(
                      (c) => c + events.filter((e) => e.outcome === "passed").length
                    );
                    advance();
                  }}
                />
              ) : currentTask.kind === "concept_sorter" ? (
                <ConceptSorterTask
                  chunk={
                    MICRO_CHUNKS.find((c) => c.chunkId === currentTask.chunkIds[0])!
                  }
                  onComplete={(ev) => {
                    onRecordEvents([ev]);
                    setCompletedEventsCount((c) => c + 1);
                    if (ev.outcome === "passed") setPassedCount((c) => c + 1);
                    advance();
                  }}
                />
              ) : currentTask.kind === "leech_rehab" ? (
                <LeechStoryWorkshopTask
                  chunk={
                    MICRO_CHUNKS.find((c) => c.chunkId === currentTask.chunkIds[0])!
                  }
                  savedKeyword={savedKeywords[currentTask.chunkIds[0]] ?? ""}
                  onComplete={(ev) => {
                    onRecordEvents([ev]);
                    setCompletedEventsCount((c) => c + 1);
                    setPassedCount((c) => c + 1);
                    advance();
                  }}
                />
              ) : (
                <ClozeBuilderTask
                  chunk={
                    MICRO_CHUNKS.find((c) => c.chunkId === currentTask.chunkIds[0])!
                  }
                  isLearningStep={
                    (progressMap[currentTask.chunkIds[0]]?.learningStepIndex ?? 1) ===
                    0
                  }
                  onComplete={(ev, passed) => {
                    onRecordEvents([ev]);
                    setCompletedEventsCount((c) => c + 1);
                    if (passed) setPassedCount((c) => c + 1);
                    advance();
                  }}
                />
              )}
            </motion.div>
          </AnimatePresence>
        </div>
      </main>
    </div>
  );
}
