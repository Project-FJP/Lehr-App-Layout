"use client";

import { useEffect, useMemo, useState } from "react";
import {
  evaluateConfidenceCalibration,
  type CalibrationSample,
} from "@/lib/evaluator";
import {
  applyReviewEvent,
  fixDeviceEventTimestamps,
  type ReviewEvent,
  type UserProgressState,
} from "@/lib/fsrs6";
import {
  BASE_SEED_UTC,
  createInitialProgressMap,
  MICRO_CHUNKS,
} from "@/lib/seedData";
import { buildSessionQueue, type PlannedSessionTask } from "@/lib/session";
import {
  BrainNewsView,
  ProgressAndSettingsView,
  TodayDashboardView,
  TopicPathView,
  type UserProfileSettings,
} from "./ZoneAFocusViews";
import { ZoneBFocusSession } from "./ZoneBFocusSession";

type ZoneATab = "today" | "path" | "news" | "progress";

interface PersistedState {
  profile: UserProfileSettings;
  progressMap: Record<string, UserProgressState>;
  events: ReviewEvent[];
  savedKeywords: Record<string, string>;
}

const STORAGE_KEY = "lernapp_state_v1";

const DEFAULT_PROFILE: UserProfileSettings = {
  budgetMinutes: 5,
  sensoryMode: "active",
  targetRetention: 0.9,
  weeklyGoalDays: 5,
  completedDaysThisWeek: 3,
  freezeAvailable: 1,
  interests: ["Beruf", "Reisen", "Kochen"],
  knownLanguages: ["Deutsch", "Englisch"],
  darkMode: false,
};

function createDefaultState(): PersistedState {
  return {
    profile: DEFAULT_PROFILE,
    progressMap: createInitialProgressMap(BASE_SEED_UTC),
    events: [],
    savedKeywords: {},
  };
}

export function LernAppShell() {
  const [state, setState] = useState<PersistedState>(() => createDefaultState());
  const [hydrated, setHydrated] = useState(false);
  const [activeTab, setActiveTab] = useState<ZoneATab>("today");
  const [activeSessionTasks, setActiveSessionTasks] = useState<
    PlannedSessionTask[] | null
  >(null);

  // Hydrate from localStorage once on mount
  useEffect(() => {
    try {
      const raw = window.localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw) as Partial<PersistedState>;
        if (parsed.profile && parsed.progressMap) {
          setState({
            profile: { ...DEFAULT_PROFILE, ...parsed.profile },
            progressMap: {
              ...createInitialProgressMap(BASE_SEED_UTC),
              ...parsed.progressMap,
            },
            events: Array.isArray(parsed.events) ? parsed.events : [],
            savedKeywords: parsed.savedKeywords ?? {},
          });
        }
      }
    } catch {
      // Ignore malformed local cache
    } finally {
      setHydrated(true);
    }
  }, []);

  // Persist to localStorage after hydration
  useEffect(() => {
    if (!hydrated) return;
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {
      // Ignore storage quota errors
    }
  }, [state, hydrated]);

  // Sync dark mode class on <html>
  useEffect(() => {
    document.documentElement.classList.toggle("dark", state.profile.darkMode);
  }, [state.profile.darkMode]);

  const queue = useMemo(() => {
    const candidates = MICRO_CHUNKS.map((chunk) => ({
      chunkId: chunk.chunkId,
      conceptId: chunk.conceptId,
      moduleId: chunk.moduleId,
      title: chunk.title,
      hasMemoryPairs: true,
      supportsConceptSorter: Boolean(chunk.sorterExamples?.length),
      progress: state.progressMap[chunk.chunkId],
    }));

    return buildSessionQueue({
      candidates,
      budgetMinutes: state.profile.budgetMinutes,
      nowUtc: BASE_SEED_UTC,
      targetRetention: state.profile.targetRetention,
      includeWarmUp: true,
    });
  }, [state.progressMap, state.profile.budgetMinutes, state.profile.targetRetention]);

  const calibration = useMemo(() => {
    const samples: CalibrationSample[] = state.events
      .filter((e) => e.confidenceLevel != null && e.phase === "srs_recall")
      .slice(-20)
      .map((e) => ({
        confidence: e.confidenceLevel!,
        passed: e.outcome === "passed",
      }));
    return evaluateConfidenceCalibration(samples);
  }, [state.events]);

  const handleUpdateProfile = (patch: Partial<UserProfileSettings>) => {
    setState((prev) => ({
      ...prev,
      profile: { ...prev.profile, ...patch },
    }));
  };

  const handleStartSession = (skipWarmUp: boolean) => {
    const planned = skipWarmUp
      ? queue.tasks.filter((t) => t.kind !== "brain_warmup")
      : queue.tasks;
    if (planned.length > 0) {
      setActiveSessionTasks(planned);
      return;
    }
    // Fallback single focused review if queue is currently empty
    const firstChunk = MICRO_CHUNKS[0];
    setActiveSessionTasks([
      {
        id: `practice_${firstChunk.chunkId}`,
        kind: "cloze_builder",
        title: firstChunk.title,
        estimatedSeconds: 40,
        chunkIds: [firstChunk.chunkId],
        conceptId: firstChunk.conceptId,
        priorityReason: "Freies Üben",
      },
    ]);
  };

  const handlePracticeChunk = (chunkId: string) => {
    const chunk = MICRO_CHUNKS.find((c) => c.chunkId === chunkId);
    if (!chunk) return;
    const prog = state.progressMap[chunkId];
    const kind =
      prog?.lifecycleState === "LEECH_PAUSED"
        ? "leech_rehab"
        : prog?.lifecycleState === "INTRODUCED"
        ? "connection_smith"
        : chunk.sorterExamples?.length
        ? "concept_sorter"
        : "cloze_builder";

    setActiveSessionTasks([
      {
        id: `direct_${chunkId}`,
        kind,
        title: chunk.title,
        estimatedSeconds: 45,
        chunkIds: [chunkId],
        conceptId: chunk.conceptId,
        priorityReason: "Gezielter Einstieg über Themenpfad",
      },
    ]);
  };

  const handleRecordEvents = (newEvents: ReviewEvent[]) => {
    setState((prev) => {
      const nextProgress = { ...prev.progressMap };
      const fixedEvents = fixDeviceEventTimestamps(prev.events, newEvents);
      for (const ev of fixedEvents) {
        const current = nextProgress[ev.chunkId];
        if (current) {
          nextProgress[ev.chunkId] = applyReviewEvent(
            current,
            ev,
            prev.profile.targetRetention
          );
        }
      }
      return {
        ...prev,
        progressMap: nextProgress,
        events: [...prev.events, ...fixedEvents],
      };
    });
  };

  const handleSaveKeyword = (chunkId: string, keyword: string) => {
    setState((prev) => ({
      ...prev,
      savedKeywords: { ...prev.savedKeywords, [chunkId]: keyword },
    }));
  };

  const handleExportGdpr = () => {
    const payload = JSON.stringify(
      {
        exportedAtUtc: Math.floor(Date.now() / 1000),
        profile: state.profile,
        progressMap: state.progressMap,
        reviewEvents: state.events,
        savedKeywords: state.savedKeywords,
      },
      null,
      2
    );
    const blob = new Blob([payload], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = "lernapp-dsgvo-export.json";
    a.click();
    URL.revokeObjectURL(url);
  };

  const handleResetAllData = () => {
    try {
      window.localStorage.removeItem(STORAGE_KEY);
    } catch {
      // ignore
    }
    setState(createDefaultState());
  };

  // ZONE B — Absolute cognitive calm: zero navigation bar, zero news banners
  if (activeSessionTasks) {
    return (
      <ZoneBFocusSession
        tasks={activeSessionTasks}
        sensoryMode={state.profile.sensoryMode}
        progressMap={state.progressMap}
        savedKeywords={state.savedKeywords}
        onRecordEvents={handleRecordEvents}
        onSaveKeyword={handleSaveKeyword}
        onExit={() => setActiveSessionTasks(null)}
      />
    );
  }

  // ZONE A — 3-Zone Top Bar Contract
  const navItems: { id: ZoneATab; label: string; mobileLabel: string }[] = [
    { id: "today", label: "Heute", mobileLabel: "Heute" },
    { id: "path", label: "Themenpfad", mobileLabel: "Pfad" },
    { id: "news", label: "Gehirn & Wissen", mobileLabel: "Wissen" },
    { id: "progress", label: "Fortschritt", mobileLabel: "Fortschritt" },
  ];

  return (
    <div className="min-h-screen flex flex-col">
      <header className="sticky top-0 z-20 bg-white/95 dark:bg-[#0B1120]/95 backdrop-blur border-b border-slate-200 dark:border-slate-800">
        <div className="max-w-[1200px] mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-8">
          <button
            type="button"
            onClick={() => setActiveTab("today")}
            className="font-display text-lg font-bold tracking-tight text-slate-900 dark:text-slate-50 whitespace-nowrap shrink-0 cursor-pointer"
          >
            LernApp
          </button>

          <nav
            aria-label="Hauptnavigation"
            className="hidden md:flex items-center gap-7"
          >
            {navItems.map((item) => {
              const active = activeTab === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setActiveTab(item.id)}
                  aria-current={active ? "page" : undefined}
                  className={`py-1 text-sm font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                    active
                      ? "text-blue-700 dark:text-blue-400 underline underline-offset-8 decoration-2"
                      : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100"
                  }`}
                >
                  {item.label}
                </button>
              );
            })}
          </nav>

          <div className="shrink-0">
            <button
              type="button"
              onClick={() => handleStartSession(false)}
              className="min-h-[44px] px-4 py-2 rounded-xl bg-blue-700 hover:bg-blue-800 text-white text-sm font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Fokus starten
            </button>
          </div>
        </div>
      </header>

      <main className="flex-1 max-w-[1200px] w-full mx-auto px-4 sm:px-6 py-8 pb-24 md:pb-12">
        {activeTab === "today" && (
          <TodayDashboardView
            profile={state.profile}
            queue={queue}
            progressMap={state.progressMap}
            onUpdateProfile={handleUpdateProfile}
            onStartSession={handleStartSession}
            onOpenNews={() => setActiveTab("news")}
          />
        )}
        {activeTab === "path" && (
          <TopicPathView
            progressMap={state.progressMap}
            onPracticeChunk={handlePracticeChunk}
          />
        )}
        {activeTab === "news" && (
          <BrainNewsView targetRetention={state.profile.targetRetention} />
        )}
        {activeTab === "progress" && (
          <ProgressAndSettingsView
            profile={state.profile}
            progressMap={state.progressMap}
            calibration={calibration}
            totalEventsCount={state.events.length}
            onUpdateProfile={handleUpdateProfile}
            onExportGdpr={handleExportGdpr}
            onResetAllData={handleResetAllData}
          />
        )}
      </main>

      {/* Mobile Bottom Navigation Bar (< 768px / Compact MD3 Breakpoint) */}
      <nav
        aria-label="Mobile Navigation"
        className="md:hidden fixed bottom-0 inset-x-0 z-20 bg-white dark:bg-[#0B1120] border-t border-slate-200 dark:border-slate-800 px-2 py-1.5"
      >
        <div className="grid grid-cols-4 gap-1">
          {navItems.map((item) => {
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => setActiveTab(item.id)}
                aria-label={item.label}
                aria-current={active ? "page" : undefined}
                className={`min-h-[44px] px-1 py-1.5 rounded-lg text-xs font-medium whitespace-nowrap transition-colors cursor-pointer ${
                  active
                    ? "bg-blue-50 dark:bg-blue-950/60 text-blue-700 dark:text-blue-400"
                    : "text-slate-600 dark:text-slate-400"
                }`}
              >
                {item.mobileLabel}
              </button>
            );
          })}
        </div>
      </nav>
    </div>
  );
}
