import { useMemo, useState } from "react";
import {
  CartesianGrid,
  Line,
  LineChart,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

import { EmptyState, Panel, useSize } from "./primitives";
import {
  bankroll,
  buildEquityRows,
  fmtClock,
  fmtDateTime,
  strategyColor,
  strategyName,
  type EquityPoint,
  type Strategy,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

interface TipItem {
  dataKey?: string | number;
  value?: number;
}

function EquityTooltip({
  active,
  payload,
  label,
  start = 100,
}: {
  active?: boolean;
  payload?: TipItem[];
  label?: number;
  start?: number;
}) {
  if (!active || !payload?.length) return null;
  const items = payload
    .filter(
      (p): p is { dataKey: string; value: number } =>
        typeof p.dataKey === "string" && typeof p.value === "number",
    )
    .sort((a, b) => b.value - a.value);
  return (
    <div className="rounded-md border bg-popover px-3 py-2 text-xs shadow-lg">
      <p className="num mb-1.5 text-muted-foreground">
        {typeof label === "number" ? fmtDateTime(label) : ""}
      </p>
      <ul className="space-y-1">
        {items.map((p) => (
          <li key={p.dataKey} className="flex items-center justify-between gap-4">
            <span className="flex items-center gap-1.5">
              <span
                className="size-2 rounded-full"
                style={{ backgroundColor: strategyColor(p.dataKey) }}
              />
              {strategyName(p.dataKey)}
            </span>
            <span className={cn("num font-medium", p.value >= start ? "text-gain" : "text-loss")}>
              {p.value.toFixed(2)}
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}

export function EquityChart({
  points,
  strategies,
  started,
}: {
  points: EquityPoint[];
  strategies: Strategy[];
  started: number | null;
}) {
  const size = useSize();
  const [hidden, setHidden] = useState<ReadonlySet<string>>(new Set());
  const ids = useMemo(() => strategies.map((s) => s.id), [strategies]);
  const rows = useMemo(
    () => buildEquityRows(points, ids, started, size),
    [points, ids, started, size],
  );
  const lineIds = useMemo(() => {
    const first = rows[0];
    return first ? Object.keys(first).filter((k) => k !== "ts") : ids;
  }, [rows, ids]);

  const toggle = (id: string) =>
    setHidden((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });

  return (
    <Panel
      title="Equity"
      hint={`Account value after each closed trade. Every strategy starts at $${bankroll(size)}, $${size} per trade.`}
    >
      {rows.length === 0 ? (
        <EmptyState
          title="No closed trades to chart yet"
          hint={`Each strategy's line starts at $${bankroll(size)} and steps with every closed trade.`}
        />
      ) : (
        <div className="p-3 sm:p-4">
          <div
            className="mb-3 flex flex-wrap gap-1.5"
            role="group"
            aria-label="Show or hide strategies"
          >
            {lineIds.map((id) => {
              const off = hidden.has(id);
              const color = strategyColor(id);
              return (
                <button
                  key={id}
                  type="button"
                  aria-pressed={!off}
                  onClick={() => toggle(id)}
                  className={cn(
                    "inline-flex items-center gap-1.5 rounded-sm border px-2 py-1 text-xs transition-opacity focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden",
                    off ? "text-muted-foreground opacity-50" : "text-foreground",
                  )}
                >
                  <span
                    className="h-0.5 w-3 rounded-full"
                    style={{ backgroundColor: off ? "var(--muted-foreground)" : color }}
                  />
                  <span className={cn(off && "line-through")}>{strategyName(id)}</span>
                </button>
              );
            })}
          </div>
          <div className="h-[260px] w-full sm:h-[340px]">
            <ResponsiveContainer width="100%" height="100%">
              <LineChart data={rows} margin={{ top: 6, right: 8, bottom: 0, left: 0 }}>
                <CartesianGrid stroke="var(--border)" strokeDasharray="2 4" vertical={false} />
                <XAxis
                  dataKey="ts"
                  type="number"
                  domain={["dataMin", "dataMax"]}
                  tickFormatter={(v: number) => fmtClock(v)}
                  tick={{
                    fill: "var(--muted-foreground)",
                    fontSize: 11,
                    fontFamily: "var(--font-mono)",
                  }}
                  stroke="var(--border)"
                  tickLine={false}
                  minTickGap={48}
                />
                <YAxis
                  width={44}
                  domain={["auto", "auto"]}
                  tick={{
                    fill: "var(--muted-foreground)",
                    fontSize: 11,
                    fontFamily: "var(--font-mono)",
                  }}
                  stroke="var(--border)"
                  tickLine={false}
                  axisLine={false}
                />
                <Tooltip
                  content={<EquityTooltip start={bankroll(size)} />}
                  cursor={{ stroke: "var(--muted-foreground)", strokeDasharray: "3 3" }}
                />
                <ReferenceLine
                  y={bankroll(size)}
                  stroke="var(--muted-foreground)"
                  strokeDasharray="6 4"
                />
                {lineIds.map((id) => (
                  <Line
                    key={id}
                    dataKey={id}
                    type="stepAfter"
                    stroke={strategyColor(id)}
                    strokeWidth={1.75}
                    dot={false}
                    activeDot={{ r: 3 }}
                    hide={hidden.has(id)}
                    isAnimationActive={false}
                  />
                ))}
              </LineChart>
            </ResponsiveContainer>
          </div>
        </div>
      )}
    </Panel>
  );
}
