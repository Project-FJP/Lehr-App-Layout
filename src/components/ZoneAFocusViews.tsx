"use client";

import { useState } from "react";
import {
  ArrowRight,
  Check,
  Download,
  ExternalLink,
  Lock,
  Moon,
  Play,
  RotateCcw,
  ShieldAlert,
  Sun,
} from "lucide-react";
import type { CalibrationMetrics } from "@/lib/evaluator";
import type { LifecycleState, UserProgressState } from "@/lib/fsrs6";
import {
  CONCEPT_NODES,
  CONCEPT_PREREQUISITES,
  MICRO_CHUNKS,
  STUDY_NEWS_ITEMS,
  type MicroChunk,
} from "@/lib/seedData";
import {
  getUnlockedConceptIds,
  validatePrerequisiteDag,
  type PlannedSessionTask,
  type SessionQueueResult,
} from "@/lib/session";
import { FsrsCurveExplorer } from "./FsrsCurveExplorer";

export type SensoryMode = "active" | "commute";

export interface UserProfileSettings {
  budgetMinutes: 2 | 5 | 10;
  sensoryMode: SensoryMode;
  targetRetention: number;
  weeklyGoalDays: number;
  completedDaysThisWeek: number;
  freezeAvailable: number;
  interests: string[];
  knownLanguages: string[];
  darkMode: boolean;
}

const LIFECYCLE_LABELS: Record<LifecycleState, string> = {
  LOCKED: "Gesperrt",
  INTRODUCED: "Freigeschaltet",
  IN_SRS: "Aktiv im SRS",
  MASTERED: "Gemeistert",
  LEECH_PAUSED: "Leech pausiert",
  ARCHIVED: "Archiviert",
};

export function TodayDashboardView({
  profile,
  queue,
  progressMap,
  onUpdateProfile,
  onStartSession,
  onOpenNews,
}: {
  profile: UserProfileSettings;
  queue: SessionQueueResult;
  progressMap: Record<string, UserProgressState>;
  onUpdateProfile: (patch: Partial<UserProfileSettings>) => void;
  onStartSession: (skipWarmUp: boolean, focusChunkId?: string) => void;
  onOpenNews: () => void;
}) {
  const leechCount = Object.values(progressMap).filter(
    (p) => p.lifecycleState === "LEECH_PAUSED"
  ).length;
  const masteredCount = Object.values(progressMap).filter(
    (p) => p.lifecycleState === "MASTERED"
  ).length;
  const activeSrsCount = Object.values(progressMap).filter(
    (p) => p.lifecycleState === "IN_SRS"
  ).length;

  const featuredStudy = STUDY_NEWS_ITEMS.find(
    (item) => item.newsId === "research_ronca_2026"
  )!;

  return (
    <div className="space-y-10">
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
        {/* Primary Focus Card (MD3 ElevatedCard, 28px ExtraLarge radius) */}
        <section className="lg:col-span-8 rounded-[28px] bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-8 shadow-sm">
          <div className="flex flex-wrap items-center justify-between gap-3 text-xs text-slate-500 dark:text-slate-400">
            <span>Alltags- &amp; Berufs-Spanisch (A1–B1)</span>
            <span className="font-mono tabular-nums">
              {queue.usedSeconds} s / {queue.budgetSeconds} s geplant
            </span>
          </div>

          <h1 className="font-display text-3xl sm:text-4xl font-semibold tracking-tight text-slate-900 dark:text-slate-50 mt-3 text-balance">
            Deine heutige Fokus-Einheit steht bereit.
          </h1>
          <p className="text-slate-600 dark:text-slate-400 mt-3 max-w-2xl leading-relaxed">
            Exakte Sekunden-Budgetierung nach FSRS-6 ohne Zeitdruck. Bei hohem
            Rückstand pausiert der Planer neue Inhalte automatisch, damit
            bestehendes Wissen sicher gefestigt wird.
          </p>

          {/* Controls: Budget (2 / 5 / 10 Min) & Sensory Mode (Aktiv / Unterwegs) */}
          <div className="mt-7 grid grid-cols-1 sm:grid-cols-2 gap-6">
            <div>
              <span className="block text-xs font-medium text-slate-600 dark:text-slate-400 mb-2">
                Tages-Zeitbudget
              </span>
              <div
                className="grid grid-cols-3 w-full sm:inline-flex sm:w-auto p-1 rounded-xl bg-slate-100 dark:bg-slate-800"
                role="group"
                aria-label="Zeitbudget wählen"
              >
                {([2, 5, 10] as const).map((min) => {
                  const active = profile.budgetMinutes === min;
                  return (
                    <button
                      key={min}
                      type="button"
                      onClick={() => onUpdateProfile({ budgetMinutes: min })}
                      className={`min-h-[44px] px-3 sm:px-4 py-2 text-xs sm:text-sm font-medium rounded-lg transition-colors whitespace-nowrap cursor-pointer ${
                        active
                          ? "bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-50 shadow-sm"
                          : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-200"
                      }`}
                      aria-pressed={active}
                    >
                      {min} Min
                    </button>
                  );
                })}
              </div>
            </div>

            <div>
              <span className="block text-xs font-medium text-slate-600 dark:text-slate-400 mb-2">
                Multisensorik-Modus
              </span>
              <div
                className="grid grid-cols-2 w-full sm:inline-flex sm:w-auto p-1 rounded-xl bg-slate-100 dark:bg-slate-800"
                role="group"
                aria-label="Multisensorik-Modus wählen"
              >
                {(
                  [
                    {
                      id: "active",
                      label: "Aktiv (laut / Gestik)",
                      shortLabel: "Aktiv (Gestik)",
                    },
                    {
                      id: "commute",
                      label: "Unterwegs (mental)",
                      shortLabel: "Unterwegs",
                    },
                  ] as const
                ).map((mode) => {
                  const active = profile.sensoryMode === mode.id;
                  return (
                    <button
                      key={mode.id}
                      type="button"
                      onClick={() => onUpdateProfile({ sensoryMode: mode.id })}
                      aria-label={mode.label}
                      className={`min-h-[44px] px-2.5 sm:px-4 py-2 text-xs sm:text-sm font-medium rounded-lg transition-colors whitespace-nowrap cursor-pointer ${
                        active
                          ? "bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-50 shadow-sm"
                          : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-200"
                      }`}
                      aria-pressed={active}
                    >
                      <span className="sm:hidden">{mode.shortLabel}</span>
                      <span className="hidden sm:inline">{mode.label}</span>
                    </button>
                  );
                })}
              </div>
            </div>
          </div>

          {/* Primary Actions */}
          <div className="mt-8 flex flex-wrap items-center gap-3">
            <button
              type="button"
              onClick={() => onStartSession(false)}
              className="inline-flex items-center justify-center gap-2 min-h-[48px] px-6 py-3 rounded-xl bg-blue-700 hover:bg-blue-800 text-white font-medium text-sm transition-colors whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600"
            >
              <Play className="w-4 h-4" aria-hidden="true" />
              Mit Warm-Up starten ({queue.usedSeconds} s)
            </button>
            <button
              type="button"
              onClick={() => onStartSession(true)}
              className="inline-flex items-center justify-center gap-2 min-h-[48px] px-5 py-3 rounded-xl border border-slate-300 dark:border-slate-700 text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800 font-medium text-sm transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Direkt zu den Aufgaben
              <ArrowRight className="w-4 h-4" aria-hidden="true" />
            </button>
          </div>

          {/* Planned Queue Preview */}
          <div className="mt-8 pt-6 border-t border-slate-100 dark:border-slate-800">
            <div className="flex items-center justify-between gap-4 mb-4">
              <h2 className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                Geplante Reihenfolge ({queue.tasks.length} Schritte)
              </h2>
              {queue.backlogProtected && (
                <span className="text-xs text-amber-700 dark:text-amber-400 font-medium">
                  Backlog-Schutz aktiv · 0 neue Chunks
                </span>
              )}
            </div>

            <ol className="divide-y divide-slate-100 dark:divide-slate-800">
              {queue.tasks.map((task: PlannedSessionTask, index: number) => (
                <li
                  key={task.id}
                  className="py-3 flex items-center justify-between gap-4 text-sm"
                >
                  <div className="min-w-0">
                    <span className="font-mono text-xs text-slate-400 dark:text-slate-500 mr-3 tabular-nums">
                      0{index + 1}.
                    </span>
                    <span className="font-medium text-slate-900 dark:text-slate-100">
                      {task.title}
                    </span>
                    <span className="text-slate-400 dark:text-slate-600 mx-2" aria-hidden="true">
                      ·
                    </span>
                    <span className="text-xs text-slate-500 dark:text-slate-400">
                      {task.priorityReason}
                    </span>
                  </div>
                  <span className="font-mono text-xs text-slate-500 dark:text-slate-400 tabular-nums shrink-0">
                    {task.estimatedSeconds} s
                  </span>
                </li>
              ))}
            </ol>
          </div>
        </section>

        {/* Right Column: Pressure-Free Weekly Goal + Quiet Science Preview */}
        <aside className="lg:col-span-4 space-y-6">
          <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6">
            <h2 className="font-display text-base font-semibold text-slate-900 dark:text-slate-100">
              Druckfreies Wochenziel
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
              Kein strafender Streak · {profile.freezeAvailable} Wochen-Freeze verfügbar
            </p>

            <div className="mt-5 flex items-baseline justify-between">
              <span className="font-mono text-3xl font-semibold text-slate-900 dark:text-slate-50 tabular-nums">
                {profile.completedDaysThisWeek} / {profile.weeklyGoalDays}
              </span>
              <span className="text-xs text-slate-500 dark:text-slate-400">
                Tage diese Woche
              </span>
            </div>

            <div className="mt-3 h-2 w-full rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden">
              <div
                className="h-full bg-blue-700 dark:bg-blue-500 rounded-full transition-all"
                style={{
                  width: `${Math.min(
                    100,
                    (profile.completedDaysThisWeek / profile.weeklyGoalDays) * 100
                  )}%`,
                }}
              />
            </div>

            <dl className="mt-6 pt-5 border-t border-slate-100 dark:border-slate-800 grid grid-cols-3 gap-4 text-center">
              <div>
                <dt className="text-xs text-slate-500 dark:text-slate-400">Im SRS</dt>
                <dd className="font-mono text-lg font-semibold text-slate-900 dark:text-slate-100 tabular-nums mt-0.5">
                  {activeSrsCount}
                </dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500 dark:text-slate-400">Gemeistert</dt>
                <dd className="font-mono text-lg font-semibold text-emerald-700 dark:text-emerald-400 tabular-nums mt-0.5">
                  {masteredCount}
                </dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500 dark:text-slate-400">Leech</dt>
                <dd className="font-mono text-lg font-semibold text-amber-700 dark:text-amber-400 tabular-nums mt-0.5">
                  {leechCount}
                </dd>
              </div>
            </dl>
          </div>

          <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6">
            <div className="text-xs text-slate-500 dark:text-slate-400">
              <span>Wissens-Impuls</span>
              <span className="mx-1.5" aria-hidden="true">·</span>
              <span className="font-medium text-sky-700 dark:text-sky-400">
                {featuredStudy.evidenceLabel}
              </span>
            </div>
            <h3 className="font-display text-base font-semibold text-slate-900 dark:text-slate-100 mt-2">
              {featuredStudy.title}
            </h3>
            <p className="text-sm text-slate-600 dark:text-slate-400 mt-2 leading-relaxed">
              {featuredStudy.practiceTakeawayMd}
            </p>
            <button
              type="button"
              onClick={onOpenNews}
              className="mt-4 inline-flex items-center gap-1.5 text-sm font-medium text-blue-700 dark:text-blue-400 hover:underline cursor-pointer min-h-[40px]"
            >
              Alle Forschungs-News &amp; FSRS-Kurve öffnen
              <ArrowRight className="w-4 h-4" aria-hidden="true" />
            </button>
          </div>
        </aside>
      </div>
    </div>
  );
}

export function TopicPathView({
  progressMap,
  onPracticeChunk,
}: {
  progressMap: Record<string, UserProgressState>;
  onPracticeChunk: (chunkId: string) => void;
}) {
  const dagCheck = validatePrerequisiteDag(CONCEPT_NODES, CONCEPT_PREREQUISITES);

  // Derive concept-level states from constituent chunks
  const conceptStates: Record<string, LifecycleState> = {};
  for (const node of CONCEPT_NODES) {
    const chunks = MICRO_CHUNKS.filter((c) => c.conceptId === node.conceptId);
    const states = chunks.map((c) => progressMap[c.chunkId]?.lifecycleState ?? "LOCKED");
    if (states.every((s) => s === "MASTERED")) {
      conceptStates[node.conceptId] = "MASTERED";
    } else if (states.some((s) => s === "LEECH_PAUSED")) {
      conceptStates[node.conceptId] = "LEECH_PAUSED";
    } else if (states.some((s) => s === "IN_SRS" || s === "MASTERED")) {
      conceptStates[node.conceptId] = "IN_SRS";
    } else {
      conceptStates[node.conceptId] = "INTRODUCED";
    }
  }

  const unlockedIds = new Set(
    getUnlockedConceptIds(CONCEPT_NODES, CONCEPT_PREREQUISITES, conceptStates)
  );

  return (
    <div className="space-y-8">
      <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl sm:text-3xl font-semibold text-slate-900 dark:text-slate-50">
            Themenpfad &amp; Wissensgraph
          </h1>
          <p className="text-sm text-slate-600 dark:text-slate-400 mt-1.5 max-w-2xl">
            Gerichteter azyklischer Prerequisite-Graph (DAG) für das Referenzpaket
            Alltags- &amp; Berufs-Spanisch (A1–B1). Konzepte öffnen sich erst nach
            gefestigten Grundlagen.
          </p>
        </div>
        <div className="text-xs font-mono text-slate-500 dark:text-slate-400">
          DAG-Prüfung: {dagCheck.isValid ? "Zyklenfrei (3 Knoten)" : "Fehler"}
        </div>
      </div>

      <div className="space-y-6">
        {CONCEPT_NODES.map((node, idx) => {
          const prereqs = CONCEPT_PREREQUISITES.filter(
            (e) => e.conceptId === node.conceptId
          ).map((e) =>
            CONCEPT_NODES.find((n) => n.conceptId === e.prerequisiteConceptId)?.title
          );
          const chunks: MicroChunk[] = MICRO_CHUNKS.filter(
            (c) => c.conceptId === node.conceptId
          );
          const isUnlocked = unlockedIds.has(node.conceptId);
          const conceptState = isUnlocked
            ? conceptStates[node.conceptId]
            : "LOCKED";

          return (
            <section
              key={node.conceptId}
              className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6"
            >
              <div className="flex flex-col sm:flex-row sm:items-baseline justify-between gap-2 pb-4 border-b border-slate-100 dark:border-slate-800">
                <div>
                  <div className="text-xs text-slate-500 dark:text-slate-400">
                    <span>0{idx + 1}. Konzept</span>
                    <span className="mx-1.5" aria-hidden="true">·</span>
                    <span>
                      {prereqs.length > 0
                        ? `Voraussetzung: ${prereqs.join(", ")}`
                        : "Einstiegs-Knoten"}
                    </span>
                  </div>
                  <h2 className="font-display text-lg font-semibold text-slate-900 dark:text-slate-100 mt-1">
                    {node.title}
                  </h2>
                  <p className="text-sm text-slate-600 dark:text-slate-400 mt-1">
                    {node.summaryMd}
                  </p>
                </div>

                <div className="text-xs font-medium text-slate-700 dark:text-slate-300 shrink-0 flex items-center gap-1.5">
                  {conceptState === "LOCKED" && (
                    <Lock className="w-3.5 h-3.5 text-slate-400" aria-hidden="true" />
                  )}
                  {conceptState === "LEECH_PAUSED" && (
                    <ShieldAlert
                      className="w-3.5 h-3.5 text-amber-600 dark:text-amber-400"
                      aria-hidden="true"
                    />
                  )}
                  {conceptState === "MASTERED" && (
                    <Check
                      className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400"
                      aria-hidden="true"
                    />
                  )}
                  <span>{LIFECYCLE_LABELS[conceptState]}</span>
                </div>
              </div>

              <ul className="divide-y divide-slate-100 dark:divide-slate-800 mt-2">
                {chunks.map((chunk) => {
                  const prog = progressMap[chunk.chunkId];
                  const st = prog?.lifecycleState ?? "INTRODUCED";
                  return (
                    <li
                      key={chunk.chunkId}
                      className="py-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3"
                    >
                      <div className="min-w-0">
                        <div className="font-medium text-sm text-slate-900 dark:text-slate-100">
                          {chunk.title}
                        </div>
                        <div className="text-xs text-slate-500 dark:text-slate-400 mt-0.5 flex flex-wrap items-center gap-x-2">
                          <span
                            className={
                              st === "LEECH_PAUSED"
                                ? "text-amber-700 dark:text-amber-400 font-medium"
                                : st === "MASTERED"
                                ? "text-emerald-700 dark:text-emerald-400 font-medium"
                                : ""
                            }
                          >
                            {LIFECYCLE_LABELS[st]}
                          </span>
                          <span aria-hidden="true">·</span>
                          <span className="font-mono tabular-nums">
                            S={prog ? prog.fsrsStability.toFixed(1) : "0.0"}d
                          </span>
                          <span aria-hidden="true">·</span>
                          <span className="font-mono tabular-nums">
                            D={prog ? prog.fsrsDifficulty.toFixed(1) : "5.0"}
                          </span>
                          <span aria-hidden="true">·</span>
                          <span className="font-mono tabular-nums">
                            {prog?.reps ?? 0} Wdh.
                          </span>
                        </div>
                      </div>

                      <button
                        type="button"
                        onClick={() => onPracticeChunk(chunk.chunkId)}
                        className="min-h-[44px] px-4 py-2 rounded-lg text-xs font-medium border border-slate-300 dark:border-slate-700 text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                      >
                        {st === "LEECH_PAUSED"
                          ? "Leech-Werkstatt öffnen"
                          : st === "INTRODUCED"
                          ? "Neu verstehen"
                          : "Gezielt üben"}
                      </button>
                    </li>
                  );
                })}
              </ul>
            </section>
          );
        })}
      </div>
    </div>
  );
}

export function BrainNewsView({
  targetRetention,
}: {
  targetRetention: number;
}) {
  const [activeTab, setActiveTab] = useState<"research" | "practice_tip">(
    "research"
  );
  const [selectedTopic, setSelectedTopic] = useState<string>("Alle");

  const itemsInTab = STUDY_NEWS_ITEMS.filter(
    (item) => item.category === activeTab
  );
  const topics = ["Alle", ...Array.from(new Set(itemsInTab.map((i) => i.topicTag)))];
  const visibleItems =
    selectedTopic === "Alle"
      ? itemsInTab
      : itemsInTab.filter((i) => i.topicTag === selectedTopic);

  return (
    <div className="space-y-8">
      <div>
        <h1 className="font-display text-2xl sm:text-3xl font-semibold text-slate-900 dark:text-slate-50">
          Gehirn &amp; Evidenz-Wissen
        </h1>
        <p className="text-sm text-slate-600 dark:text-slate-400 mt-1.5 max-w-2xl">
          Klare Trennung zwischen erprobten Lernstrategien und peer-reviewed
          Forschung mit transparenter Evidenz-Stufe und Anti-Neuromythen-Einordnung.
        </p>
      </div>

      {/* Interactive Tabs + Topic Filter */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div
          className="inline-flex p-1 rounded-xl bg-slate-100 dark:bg-slate-800"
          role="tablist"
          aria-label="Wissensbereich wählen"
        >
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === "research"}
            onClick={() => {
              setActiveTab("research");
              setSelectedTopic("Alle");
            }}
            className={`min-h-[44px] px-4 py-2 text-sm font-medium rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
              activeTab === "research"
                ? "bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-50 shadow-sm"
                : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-200"
            }`}
          >
            Peer-Reviewed Forschungs-News
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === "practice_tip"}
            onClick={() => {
              setActiveTab("practice_tip");
              setSelectedTopic("Alle");
            }}
            className={`min-h-[44px] px-4 py-2 text-sm font-medium rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
              activeTab === "practice_tip"
                ? "bg-white dark:bg-slate-950 text-slate-900 dark:text-slate-50 shadow-sm"
                : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-200"
            }`}
          >
            Praxis-Tipps &amp; Tricks
          </button>
        </div>

        <div className="flex flex-wrap items-center gap-2" role="group" aria-label="Themenfilter">
          {topics.map((topic) => (
            <button
              key={topic}
              type="button"
              onClick={() => setSelectedTopic(topic)}
              className={`min-h-[40px] px-3.5 py-1.5 text-xs font-medium rounded-lg border transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                selectedTopic === topic
                  ? "bg-slate-900 text-white border-slate-900 dark:bg-slate-100 dark:text-slate-900 dark:border-slate-100"
                  : "border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-300 hover:bg-slate-50 dark:hover:bg-slate-800"
              }`}
              aria-pressed={selectedTopic === topic}
            >
              {topic}
            </button>
          ))}
        </div>
      </div>

      {/* Articles */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {visibleItems.map((item) => (
          <article
            key={item.newsId}
            className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 flex flex-col justify-between"
          >
            <div>
              <div className="flex flex-wrap items-center gap-x-2 text-xs text-slate-500 dark:text-slate-400">
                <span
                  className={`font-semibold ${
                    item.evidenceLevel === "human_rct"
                      ? "text-sky-700 dark:text-sky-400"
                      : item.evidenceLevel === "animal_preclinical"
                      ? "text-amber-700 dark:text-amber-400"
                      : "text-slate-700 dark:text-slate-300"
                  }`}
                >
                  Evidenz: {item.evidenceLabel}
                </span>
                <span aria-hidden="true">·</span>
                <span>{item.topicTag}</span>
                <span aria-hidden="true">·</span>
                <span className="font-mono tabular-nums">{item.publishedDate}</span>
              </div>

              <h2 className="font-display text-lg font-semibold text-slate-900 dark:text-slate-100 mt-2.5">
                {item.title}
              </h2>
              <p className="text-sm text-slate-600 dark:text-slate-400 mt-2 leading-relaxed">
                {item.summaryMd}
              </p>

              <div className="mt-4 pt-4 border-t border-slate-100 dark:border-slate-800">
                <div className="text-xs font-semibold text-slate-800 dark:text-slate-200">
                  Praxis-Takeaway
                </div>
                <p className="text-sm text-slate-700 dark:text-slate-300 mt-1 leading-relaxed">
                  {item.practiceTakeawayMd}
                </p>
              </div>
            </div>

            <div className="mt-5 pt-4 border-t border-slate-100 dark:border-slate-800 flex items-center justify-between gap-3 text-xs">
              <span className="text-slate-500 dark:text-slate-400 truncate">
                {item.citation}
              </span>
              <a
                href={item.sourceUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-1 font-medium text-blue-700 dark:text-blue-400 hover:underline whitespace-nowrap shrink-0"
              >
                Quelle / DOI
                <ExternalLink className="w-3.5 h-3.5" aria-hidden="true" />
              </a>
            </div>
          </article>
        ))}
      </div>

      {/* Live FSRS-6 Forgetting Curve Sandbox */}
      <FsrsCurveExplorer initialTargetRetention={targetRetention} />
    </div>
  );
}

export function ProgressAndSettingsView({
  profile,
  progressMap,
  calibration,
  totalEventsCount,
  onUpdateProfile,
  onExportGdpr,
  onResetAllData,
}: {
  profile: UserProfileSettings;
  progressMap: Record<string, UserProgressState>;
  calibration: CalibrationMetrics;
  totalEventsCount: number;
  onUpdateProfile: (patch: Partial<UserProfileSettings>) => void;
  onExportGdpr: () => void;
  onResetAllData: () => void;
}) {
  const [confirmWipeStep, setConfirmWipeStep] = useState<0 | 1>(0);

  const allProgress = Object.values(progressMap);
  const totalChunks = allProgress.length;
  const leechCount = allProgress.filter(
    (p) => p.lifecycleState === "LEECH_PAUSED"
  ).length;
  const leechRatio = totalChunks > 0 ? (leechCount / totalChunks) * 100 : 0;

  const avgStability =
    allProgress.reduce((acc, p) => acc + p.fsrsStability, 0) /
    Math.max(1, totalChunks);

  const effectiveRetention =
    calibration.sampleCount > 0 ? calibration.objectiveAccuracy : 0.88;

  const stabilityBuckets = [
    {
      label: "< 3 Tage (Neu / Relearning)",
      count: allProgress.filter((p) => p.fsrsStability < 3).length,
    },
    {
      label: "3 – 10 Tage (Festigung)",
      count: allProgress.filter(
        (p) => p.fsrsStability >= 3 && p.fsrsStability < 10
      ).length,
    },
    {
      label: "10 – 21 Tage (Stabil)",
      count: allProgress.filter(
        (p) => p.fsrsStability >= 10 && p.fsrsStability < 21
      ).length,
    },
    {
      label: "≥ 21 Tage (Langzeit / Gemeistert)",
      count: allProgress.filter((p) => p.fsrsStability >= 21).length,
    },
  ];

  return (
    <div className="space-y-8">
      <div>
        <h1 className="font-display text-2xl sm:text-3xl font-semibold text-slate-900 dark:text-slate-50">
          Fortschritt, Kalibrierung &amp; Einstellungen
        </h1>
        <p className="text-sm text-slate-600 dark:text-slate-400 mt-1.5 max-w-2xl">
          Objektive Behaltens- und Metakognitions-Kennzahlen ohne Ranglisten oder
          Punkte-Gamification. Alle Lerndaten bleiben lokal im Browser gespeichert.
        </p>
      </div>

      {/* Key Metrics */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
        <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-5">
          <div className="text-xs text-slate-500 dark:text-slate-400">
            Effektive Retention vs. Ziel
          </div>
          <div className="font-mono text-2xl font-semibold text-slate-900 dark:text-slate-50 tabular-nums mt-2">
            {Math.round(effectiveRetention * 100)} %{" "}
            <span className="text-sm font-normal text-slate-500 dark:text-slate-400">
              / {Math.round(profile.targetRetention * 100)} %
            </span>
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-5">
          <div className="text-xs text-slate-500 dark:text-slate-400">
            Mittlere FSRS-Stabilität
          </div>
          <div className="font-mono text-2xl font-semibold text-slate-900 dark:text-slate-50 tabular-nums mt-2">
            {avgStability.toFixed(1)} Tage
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-5">
          <div className="text-xs text-slate-500 dark:text-slate-400">
            Leech-Quote
          </div>
          <div className="font-mono text-2xl font-semibold text-amber-700 dark:text-amber-400 tabular-nums mt-2">
            {leechRatio.toFixed(0)} %{" "}
            <span className="text-sm font-normal text-slate-500 dark:text-slate-400">
              ({leechCount} Karten)
            </span>
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-5">
          <div className="text-xs text-slate-500 dark:text-slate-400">
            Kalibrierungs-Delta ({calibration.sampleCount} Wetten)
          </div>
          <div className="font-mono text-2xl font-semibold text-slate-900 dark:text-slate-50 tabular-nums mt-2">
            {calibration.sampleCount === 0
              ? "±0.00"
              : `${calibration.delta >= 0 ? "+" : ""}${(
                  calibration.delta * 100
                ).toFixed(0)} %`}
          </div>
          <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
            {calibration.shouldTriggerCalibrationCheck
              ? "Überkonfidenz (> +12 %) erkannt"
              : "Gut kalibriert"}
          </p>
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8">
        {/* Stability Distribution */}
        <section className="lg:col-span-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6">
          <h2 className="font-display text-base font-semibold text-slate-900 dark:text-slate-100">
            Stabilitätsverteilung ({totalChunks} Chunks)
          </h2>
          <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
            Protokollierte Lern-Events lokal: {totalEventsCount}
          </p>
          <div className="mt-5 space-y-4">
            {stabilityBuckets.map((bucket) => (
              <div key={bucket.label}>
                <div className="flex justify-between text-xs text-slate-700 dark:text-slate-300 mb-1.5">
                  <span>{bucket.label}</span>
                  <span className="font-mono tabular-nums">{bucket.count}</span>
                </div>
                <div className="h-2 rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden">
                  <div
                    className="h-full rounded-full bg-blue-700 dark:bg-blue-500"
                    style={{
                      width: `${(bucket.count / Math.max(1, totalChunks)) * 100}%`,
                    }}
                  />
                </div>
              </div>
            ))}
          </div>
        </section>

        {/* Settings & GDPR Control (S-07) */}
        <section className="lg:col-span-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 space-y-6">
          <h2 className="font-display text-base font-semibold text-slate-900 dark:text-slate-100">
            Einstellungen &amp; Datenschutz (S-07)
          </h2>

          <div>
            <div className="flex justify-between text-sm font-medium text-slate-800 dark:text-slate-200 mb-1.5">
              <label htmlFor="settings-retention-slider">
                FSRS-6 Zielretention
              </label>
              <span className="font-mono tabular-nums">
                {Math.round(profile.targetRetention * 100)} %
              </span>
            </div>
            <input
              id="settings-retention-slider"
              type="range"
              min={0.8}
              max={0.95}
              step={0.01}
              value={profile.targetRetention}
              onChange={(e) =>
                onUpdateProfile({ targetRetention: parseFloat(e.target.value) })
              }
              className="w-full accent-blue-700 cursor-pointer"
            />
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
              Höhere Zielretention verkürzt die Wiederholungsintervalle (Standard: 90 %).
            </p>
          </div>

          <div className="flex items-center justify-between gap-4 pt-4 border-t border-slate-100 dark:border-slate-800">
            <div>
              <div className="text-sm font-medium text-slate-800 dark:text-slate-200">
                Darstellung (WCAG AA)
              </div>
              <div className="text-xs text-slate-500 dark:text-slate-400">
                Helles oder dunkles Material-3-Farbschema
              </div>
            </div>
            <button
              type="button"
              onClick={() => onUpdateProfile({ darkMode: !profile.darkMode })}
              className="inline-flex items-center gap-2 min-h-[44px] px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-700 text-sm font-medium text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800 transition-colors cursor-pointer"
            >
              {profile.darkMode ? (
                <>
                  <Sun className="w-4 h-4" aria-hidden="true" /> Hell
                </>
              ) : (
                <>
                  <Moon className="w-4 h-4" aria-hidden="true" /> Dunkel
                </>
              )}
            </button>
          </div>

          <div className="pt-4 border-t border-slate-100 dark:border-slate-800 flex flex-wrap items-center gap-3">
            <button
              type="button"
              onClick={onExportGdpr}
              className="inline-flex items-center gap-2 min-h-[44px] px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-700 text-sm font-medium text-slate-800 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-slate-800 transition-colors cursor-pointer"
            >
              <Download className="w-4 h-4" aria-hidden="true" />
              DSGVO-Export (JSON)
            </button>

            {confirmWipeStep === 0 ? (
              <button
                type="button"
                onClick={() => setConfirmWipeStep(1)}
                className="inline-flex items-center gap-2 min-h-[44px] px-4 py-2 rounded-xl border border-red-200 dark:border-red-900/60 text-sm font-medium text-red-700 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-950/40 transition-colors cursor-pointer"
              >
                <RotateCcw className="w-4 h-4" aria-hidden="true" />
                In-App-Komplett-Wipe
              </button>
            ) : (
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    onResetAllData();
                    setConfirmWipeStep(0);
                  }}
                  className="min-h-[44px] px-4 py-2 rounded-xl bg-red-600 hover:bg-red-700 text-white text-sm font-medium transition-colors cursor-pointer"
                >
                  Endgültig zurücksetzen
                </button>
                <button
                  type="button"
                  onClick={() => setConfirmWipeStep(0)}
                  className="min-h-[44px] px-3 py-2 rounded-xl text-sm text-slate-600 dark:text-slate-400 hover:underline cursor-pointer"
                >
                  Abbrechen
                </button>
              </div>
            )}
          </div>
        </section>
      </div>
    </div>
  );
}

