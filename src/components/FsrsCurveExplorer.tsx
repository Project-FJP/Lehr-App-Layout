"use client";

import { useMemo, useState } from "react";
import {
  computeDecayFactor,
  FSRS6_DEFAULT_WEIGHTS,
  nextIntervalDays,
  retrievability,
} from "@/lib/fsrs6";

export function FsrsCurveExplorer({
  initialTargetRetention = 0.9,
}: {
  initialTargetRetention?: number;
}) {
  const [stability, setStability] = useState<number>(6.0);
  const [targetRetention, setTargetRetention] = useState<number>(
    initialTargetRetention
  );
  const [w20, setW20] = useState<number>(FSRS6_DEFAULT_WEIGHTS[20]);

  const weights = useMemo(() => {
    const copy = [...FSRS6_DEFAULT_WEIGHTS];
    copy[20] = w20;
    return copy;
  }, [w20]);

  const factor = computeDecayFactor(w20);
  const rAtS = retrievability(stability, stability, weights);
  const intervalDays = nextIntervalDays(stability, targetRetention, weights);
  const maxDays = Math.max(14, Math.ceil(stability * 3));

  const chart = useMemo(() => {
    const width = 560;
    const height = 220;
    const padL = 44;
    const padR = 20;
    const padT = 18;
    const padB = 34;
    const plotW = width - padL - padR;
    const plotH = height - padT - padB;

    const xOf = (d: number) => padL + (d / maxDays) * plotW;
    const yOf = (r: number) => padT + (1 - r) * plotH;

    const pts: string[] = [];
    const steps = 60;
    for (let i = 0; i <= steps; i++) {
      const d = (i / steps) * maxDays;
      const r = retrievability(d, stability, weights);
      pts.push(`${i === 0 ? "M" : "L"} ${xOf(d).toFixed(1)} ${yOf(r).toFixed(1)}`);
    }

    const rTargetY = yOf(targetRetention);
    const intervalX = xOf(Math.min(intervalDays, maxDays));
    const stabilityX = xOf(Math.min(stability, maxDays));
    const stabilityY = yOf(0.9);

    return {
      width,
      height,
      padL,
      padR,
      padT,
      padB,
      plotW,
      plotH,
      pathD: pts.join(" "),
      xOf,
      yOf,
      rTargetY,
      intervalX,
      stabilityX,
      stabilityY,
    };
  }, [stability, targetRetention, weights, maxDays, intervalDays]);

  return (
    <section className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6">
      <div className="flex flex-col md:flex-row md:items-baseline md:justify-between gap-2 pb-5 border-b border-slate-100 dark:border-slate-800">
        <div>
          <h3 className="font-display text-lg font-semibold text-slate-900 dark:text-slate-100">
            Interaktive FSRS-6-Vergessenskurve
          </h3>
          <p className="text-sm text-slate-600 dark:text-slate-400 mt-1">
            Power-Law-Modell mit gekoppeltem Faktor für exakt 90 % Abrufwahrscheinlichkeit bei t = S.
          </p>
        </div>
        <div className="font-mono text-xs text-slate-600 dark:text-slate-300 tabular-nums">
          R(S, S) = {(rAtS * 100).toFixed(2)} % · factor = {factor.toFixed(4)}
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 pt-5 items-center">
        <div className="lg:col-span-8">
          <svg
            viewBox={`0 0 ${chart.width} ${chart.height}`}
            className="w-full h-auto overflow-visible"
            role="img"
            aria-label={`FSRS-6 Vergessenskurve bei Stabilität ${stability.toFixed(1)} Tage und Zielretention ${Math.round(targetRetention * 100)} Prozent`}
          >
            {[0.5, 0.7, 0.9, 1.0].map((tick) => {
              const y = chart.yOf(tick);
              return (
                <g key={tick}>
                  <line
                    x1={chart.padL}
                    x2={chart.width - chart.padR}
                    y1={y}
                    y2={y}
                    className="stroke-slate-200 dark:stroke-slate-800"
                    strokeDasharray={tick === 0.9 ? "4 4" : undefined}
                    strokeWidth={1}
                  />
                  <text
                    x={chart.padL - 8}
                    y={y + 4}
                    textAnchor="end"
                    className="fill-slate-500 dark:fill-slate-400 text-[10px] font-mono"
                  >
                    {Math.round(tick * 100)}%
                  </text>
                </g>
              );
            })}

            {/* Target retention line */}
            <line
              x1={chart.padL}
              x2={chart.width - chart.padR}
              y1={chart.rTargetY}
              y2={chart.rTargetY}
              className="stroke-sky-600 dark:stroke-sky-400"
              strokeDasharray="6 4"
              strokeWidth={1.5}
            />

            {/* Interval vertical line */}
            <line
              x1={chart.intervalX}
              x2={chart.intervalX}
              y1={chart.rTargetY}
              y2={chart.height - chart.padB}
              className="stroke-sky-600 dark:stroke-sky-400"
              strokeDasharray="3 3"
              strokeWidth={1.5}
            />

            {/* Main forgetting curve */}
            <path
              d={chart.pathD}
              fill="none"
              className="stroke-blue-700 dark:stroke-blue-400"
              strokeWidth={2.5}
              strokeLinecap="round"
            />

            {/* S equilibrium marker */}
            <circle
              cx={chart.stabilityX}
              cy={chart.stabilityY}
              r={4.5}
              className="fill-slate-900 dark:fill-slate-100"
            />
            <text
              x={chart.stabilityX + 8}
              y={chart.stabilityY - 8}
              className="fill-slate-700 dark:fill-slate-300 text-[10px] font-mono"
            >
              S={stability.toFixed(1)}d (90%)
            </text>

            {/* Target retention intersection marker */}
            <circle
              cx={chart.intervalX}
              cy={chart.rTargetY}
              r={5}
              className="fill-sky-600 dark:fill-sky-400"
            />

            {/* X Axis labels */}
            {[0, 0.25, 0.5, 0.75, 1].map((frac) => {
              const d = Math.round(frac * maxDays);
              const x = chart.xOf(d);
              return (
                <text
                  key={frac}
                  x={x}
                  y={chart.height - 10}
                  textAnchor="middle"
                  className="fill-slate-500 dark:fill-slate-400 text-[10px] font-mono"
                >
                  {d}d
                </text>
              );
            })}
          </svg>
        </div>

        <div className="lg:col-span-4 space-y-5">
          <div>
            <div className="flex justify-between text-xs font-medium text-slate-700 dark:text-slate-300 mb-1.5">
              <label htmlFor="fsrs-stability">Stabilität S</label>
              <span className="font-mono tabular-nums">{stability.toFixed(1)} Tage</span>
            </div>
            <input
              id="fsrs-stability"
              type="range"
              min={1}
              max={30}
              step={0.5}
              value={stability}
              onChange={(e) => setStability(parseFloat(e.target.value))}
              className="w-full accent-blue-700 cursor-pointer"
            />
          </div>

          <div>
            <div className="flex justify-between text-xs font-medium text-slate-700 dark:text-slate-300 mb-1.5">
              <label htmlFor="fsrs-retention">Zielretention r</label>
              <span className="font-mono tabular-nums">
                {Math.round(targetRetention * 100)} %
              </span>
            </div>
            <input
              id="fsrs-retention"
              type="range"
              min={0.8}
              max={0.95}
              step={0.01}
              value={targetRetention}
              onChange={(e) => setTargetRetention(parseFloat(e.target.value))}
              className="w-full accent-blue-700 cursor-pointer"
            />
          </div>

          <div>
            <div className="flex justify-between text-xs font-medium text-slate-700 dark:text-slate-300 mb-1.5">
              <label htmlFor="fsrs-w20">Kurven-Decay w20</label>
              <span className="font-mono tabular-nums">{w20.toFixed(4)}</span>
            </div>
            <input
              id="fsrs-w20"
              type="range"
              min={0.1}
              max={0.5}
              step={0.005}
              value={w20}
              onChange={(e) => setW20(parseFloat(e.target.value))}
              className="w-full accent-blue-700 cursor-pointer"
            />
          </div>

          <div className="pt-3 border-t border-slate-100 dark:border-slate-800 flex items-baseline justify-between">
            <span className="text-xs text-slate-500 dark:text-slate-400">
              Nächstes Intervall I(S, r)
            </span>
            <span className="font-mono text-base font-semibold text-blue-700 dark:text-blue-400 tabular-nums">
              {intervalDays.toFixed(1)} Tage
            </span>
          </div>
        </div>
      </div>
    </section>
  );
}
