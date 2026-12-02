import { useMemo, useState } from "react";
import { ArrowDownRight, ArrowUpRight, Minus } from "lucide-react";
import {
  Line,
  LineChart,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

import { Hint } from "./primitives";
import { SizeToggle } from "./top";
import {
  bankroll,
  buildAccountSeries,
  buildEquityRows,
  fmtDateTime,
  fmtMoney,
  fmtPct,
  fmtUsd,
  sliceRange,
  strategyColor,
  strategyName,
  verdict,
  type EquityRow,
  type Feed,
  type Strategy,
  type TradeSize,
} from "@/lib/solbot";

const RANGES = [
  { label: "1H", seconds: 3600 },
  { label: "6H", seconds: 6 * 3600 },
  { label: "1D", seconds: 86400 },
  { label: "1W", seconds: 7 * 86400 },
  { label: "All", seconds: null },
] as const;

/** Gain, loss or flat color for a dollar result. */
function toneVar(v: number | null): string {
  if (v === null || v === 0) return "var(--muted-foreground)";
  return v > 0 ? "var(--gain)" : "var(--loss)";
}

function useEquityRows(feed: Feed, size: TradeSize) {
  const ids = useMemo(() => feed.strategies.map((s) => s.id), [feed.strategies]);
  const rows = useMemo(
    () => buildEquityRows(feed.equity, ids, feed.overview.started, size),
    [feed.equity, ids, feed.overview.started, size],
  );
  return { ids, rows };
}

function AccountTooltip({
  active,
  payload,
}: {
  active?: boolean;
  payload?: { payload?: { ts: number; value: number } }[];
}) {
  const p = active ? payload?.[0]?.payload : undefined;
  if (!p) return null;
  return (
    <div className="rounded-xl border bg-popover px-3 py-2 text-xs shadow-lg">
      <p className="num text-base font-semibold">{fmtUsd(p.value, 2)}</p>
      <p className="num text-muted-foreground">{fmtDateTime(p.ts)}</p>
    </div>
  );
}

export function Hero({
  feed,
  size,
  onSize,
}: {
  feed: Feed;
  size: TradeSize;
  onSize: (s: TradeSize) => void;
}) {
  const { ids, rows } = useEquityRows(feed, size);
  const series = useMemo(() => buildAccountSeries(rows, ids, size), [rows, ids, size]);
  const [range, setRange] = useState<number | null>(null);

  const start = bankroll(size) * ids.length;
  const total = feed.strategies.reduce(
    (a, s) => a + ((size === 5 ? s.total_pnl5 : s.total_pnl) ?? 0),
    0,
  );
  const value = start + total;
  const now = feed.overview.generated ?? series[series.length - 1]?.ts ?? 0;
  const shown = sliceRange(series, range, now);
  const data = shown.length ? [...shown, { ts: now, value }] : [];
  const color = toneVar(total);
  const Arrow = total > 0 ? ArrowUpRight : total < 0 ? ArrowDownRight : Minus;

  return (
    <section aria-labelledby="account-heading" className="min-w-0">
      <p id="account-heading" className="text-sm font-medium text-muted-foreground">
        Paper account · {ids.length} strategies × ${bankroll(size)} · ${size} per trade
      </p>
      <p className="num mt-1 text-[clamp(2.5rem,7vw,3.5rem)] leading-none font-semibold tracking-tight">
        {fmtUsd(value, 2)}
      </p>
      <p
        className="mt-2 flex flex-wrap items-center gap-x-1.5 text-[15px] font-semibold"
        style={{ color }}
      >
        <Arrow className="size-4" aria-hidden="true" />
        <span className="num">
          {fmtMoney(total)} ({fmtPct(start ? (total / start) * 100 : null)})
        </span>
        <span className="font-normal text-muted-foreground">since start</span>
      </p>

      <div
        className="mt-4 h-56 sm:h-64 lg:h-[26rem]"
        role="img"
        aria-label="Combined paper account value over time"
      >
        {data.length > 1 ? (
          <ResponsiveContainer width="100%" height="100%">
            <LineChart data={data} margin={{ top: 8, right: 4, bottom: 8, left: 4 }}>
              <XAxis dataKey="ts" type="number" domain={["dataMin", "dataMax"]} hide />
              <YAxis domain={["dataMin - 4", "dataMax + 4"]} hide />
              <ReferenceLine y={start} stroke="var(--input)" strokeDasharray="2 5" />
              <Tooltip content={<AccountTooltip />} cursor={{ stroke: "var(--input)" }} />
              <Line
                type="stepAfter"
                dataKey="value"
                stroke={color}
                strokeWidth={2.25}
                dot={false}
                activeDot={{ r: 5, fill: color, stroke: "var(--background)", strokeWidth: 2 }}
                isAnimationActive={false}
              />
            </LineChart>
          </ResponsiveContainer>
        ) : (
          <div className="grid h-full place-items-center rounded-2xl bg-muted text-sm text-muted-foreground">
            The chart starts with the first closed paper trade.
          </div>
        )}
      </div>

      <div className="mt-2 flex flex-wrap items-center justify-between gap-3">
        <div role="group" aria-label="Chart range" className="flex gap-1">
          {RANGES.map((r) => {
            const on = range === r.seconds;
            return (
              <button
                key={r.label}
                type="button"
                aria-pressed={on}
                onClick={() => setRange(r.seconds)}
                className="min-h-11 min-w-12 rounded-full px-3 text-[13px] font-bold transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden"
                style={on ? { backgroundColor: color, color: "var(--background)" } : { color }}
              >
                {r.label}
              </button>
            );
          })}
        </div>
        <SizeToggle size={size} onChange={onSize} />
      </div>
    </section>
  );
}

/** Tiny line of one strategy's account value; drawn as plain SVG so dozens stay cheap. */
function Sparkline({ values, color }: { values: number[]; color: string }) {
  const w = 72;
  const h = 30;
  if (values.length < 2) {
    return (
      <svg width={w} height={h} aria-hidden="true">
        <line
          x1="2"
          x2={w - 2}
          y1={h / 2}
          y2={h / 2}
          stroke="var(--input)"
          strokeWidth="1.5"
          strokeDasharray="2 4"
        />
      </svg>
    );
  }
  const min = Math.min(...values);
  const max = Math.max(...values);
  const span = max - min || 1;
  const d = values
    .map(
      (v, i) =>
        `${i ? "L" : "M"}${(2 + (i * (w - 4)) / (values.length - 1)).toFixed(1)} ${(3 + (1 - (v - min) / span) * (h - 6)).toFixed(1)}`,
    )
    .join(" ");
  return (
    <svg width={w} height={h} aria-hidden="true">
      <path
        d={d}
        fill="none"
        stroke={color}
        strokeWidth="1.75"
        strokeLinejoin="round"
        strokeLinecap="round"
      />
    </svg>
  );
}

function strategyValues(rows: EquityRow[], id: string): number[] {
  const out: number[] = [];
  for (const r of rows) {
    const v = r[id];
    if (typeof v === "number" && out[out.length - 1] !== v) out.push(v);
  }
  return out;
}

function StrategyRow({ s, rows, size }: { s: Strategy; rows: EquityRow[]; size: TradeSize }) {
  const total = size === 5 ? s.total_pnl5 : s.total_pnl;
  const v = verdict(s);
  const color = toneVar(total);
  const status = s.trades
    ? `${s.trades} ${s.trades === 1 ? "trade" : "trades"} · win ${s.win_rate === null ? "—" : Math.round(s.win_rate)}% · ${v.label}`
    : s.open
      ? `${s.open} open · no closed trades yet`
      : "Waiting for a first trade";
  const sub = !s.active ? `Paused · ${status}` : s.focus ? status : `Background · ${status}`;
  return (
    <li
      className={
        "flex items-center gap-3 rounded-2xl px-3 py-2.5 transition-colors hover:bg-accent" +
        (s.active && s.focus ? "" : " opacity-60")
      }
    >
      <span
        className="size-2 shrink-0 rounded-full"
        style={{ backgroundColor: strategyColor(s.id) }}
        aria-hidden="true"
      />
      <div className="min-w-0 flex-1">
        <Hint content={s.desc || strategyName(s.id, s.name)} className="block max-w-full">
          <span className="line-clamp-2 block text-[15px] leading-snug font-semibold">
            {strategyName(s.id, s.name)}
          </span>
        </Hint>
        <span className="block truncate text-xs text-muted-foreground">{sub}</span>
      </div>
      <Sparkline values={strategyValues(rows, s.id)} color={color} />
      <span
        className="num min-w-[5.5rem] rounded-xl px-2.5 py-2 text-center text-sm font-bold"
        style={{ backgroundColor: color, color: "var(--background)" }}
      >
        {fmtMoney(total)}
      </span>
    </li>
  );
}

/** Focus shows only the focus strategies; All adds the ones trading in the background or paused. */
function FocusToggle({
  showAll,
  onChange,
  counts,
}: {
  showAll: boolean;
  onChange: (showAll: boolean) => void;
  counts: { active: number; all: number };
}) {
  const options = [
    { all: false, label: `Focus · ${counts.active}` },
    { all: true, label: `All · ${counts.all}` },
  ];
  return (
    <div role="group" aria-label="Strategies shown" className="flex gap-1 rounded-xl bg-muted p-1">
      {options.map((o) => (
        <button
          key={o.label}
          type="button"
          aria-pressed={showAll === o.all}
          onClick={() => onChange(o.all)}
          className={
            "num min-h-9 rounded-lg px-3 text-[13px] font-semibold transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden " +
            (showAll === o.all
              ? "bg-background text-foreground shadow-sm"
              : "text-muted-foreground hover:text-foreground")
          }
        >
          {o.label}
        </button>
      ))}
    </div>
  );
}

export function StrategyList({
  feed,
  size,
  showAll,
  onShowAll,
  counts,
}: {
  feed: Feed;
  size: TradeSize;
  showAll: boolean;
  onShowAll: (showAll: boolean) => void;
  counts: { active: number; all: number };
}) {
  const { rows } = useEquityRows(feed, size);
  const list = [...feed.strategies].sort((a, b) => a.ord - b.ord);
  return (
    <section aria-labelledby="strategies-heading" className="min-w-0">
      <div className="flex flex-wrap items-center justify-between gap-x-3 gap-y-2 px-3">
        <div className="min-w-0">
          <h2 id="strategies-heading" className="text-xl font-bold tracking-tight">
            Strategies
          </h2>
          <p className="text-xs text-muted-foreground">Total P&amp;L, after fees</p>
        </div>
        {counts.all > counts.active && counts.active > 0 ? (
          <FocusToggle showAll={showAll} onChange={onShowAll} counts={counts} />
        ) : null}
      </div>
      {list.length ? (
        <ul className="mt-2 space-y-0.5">
          {list.map((s) => (
            <StrategyRow key={s.id} s={s} rows={rows} size={size} />
          ))}
        </ul>
      ) : (
        <p className="mt-4 px-3 text-sm text-muted-foreground">No strategies in the feed yet.</p>
      )}
    </section>
  );
}
