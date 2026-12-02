import { Ago, Panel } from "./primitives";
import {
  fmtInt,
  fmtMoney,
  fmtShare,
  fmtUsd,
  toneClass,
  type Feed,
  type TradeSize,
} from "@/lib/solbot";
import { useNow } from "@/lib/use-now";
import { cn } from "@/lib/utils";
import type { ReactNode } from "react";
import { TrendingUp } from "lucide-react";

function UpdatedAgo({ at }: { at: number }) {
  const now = useNow();
  if (!at || !now) return <>connecting…</>;
  return <>{Math.max(0, now - Math.floor(at / 1000))}s ago</>;
}

export function SizeToggle({
  size,
  onChange,
}: {
  size: TradeSize;
  onChange: (size: TradeSize) => void;
}) {
  return (
    <div
      role="group"
      aria-label="Trade size"
      className="grid grid-cols-2 gap-1 rounded-xl bg-muted p-1"
    >
      {([5, 10] as const).map((s) => (
        <button
          key={s}
          type="button"
          aria-pressed={size === s}
          onClick={() => onChange(s)}
          className={cn(
            "num min-h-10 rounded-lg px-3.5 text-sm font-semibold transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden",
            size === s
              ? "bg-background text-foreground shadow-sm"
              : "text-muted-foreground hover:text-foreground",
          )}
        >
          ${s} per trade
        </button>
      ))}
    </div>
  );
}

export function Header({
  solUsd,
  updatedAt,
  isError,
}: {
  solUsd: number | null;
  updatedAt: number;
  isError: boolean;
}) {
  return (
    <header className="sticky top-0 z-30 bg-background/90 backdrop-blur-md">
      <div className="mx-auto flex max-w-[1200px] items-center justify-between gap-3 px-4 py-3 sm:px-6">
        <div className="flex min-w-0 items-center gap-2">
          <TrendingUp className="size-5 shrink-0" aria-hidden="true" />
          <h1 className="truncate text-[17px] font-bold tracking-tight">Solbot</h1>
          <span className="hidden rounded-full bg-muted px-2.5 py-1 text-[11px] font-semibold text-muted-foreground sm:inline">
            Paper trading · no real money
          </span>
        </div>
        <div className="flex shrink-0 items-center gap-3">
          <span className="num hidden text-sm text-muted-foreground sm:inline">
            SOL <span className="font-semibold text-foreground">{fmtUsd(solUsd, 2)}</span>
          </span>
          <span className="flex items-center gap-1.5 rounded-full bg-muted px-2.5 py-1.5 text-xs font-semibold">
            <span className="relative flex size-2">
              {!isError ? (
                <span className="absolute inline-flex size-full animate-ping rounded-full bg-gain opacity-60" />
              ) : null}
              <span
                className={cn(
                  "relative inline-flex size-2 rounded-full",
                  isError ? "bg-loss" : "bg-gain",
                )}
              />
            </span>
            <span className={isError ? "text-loss" : "text-foreground"}>
              {isError ? "Retrying" : "Live"}
            </span>
            <span className="num font-medium text-muted-foreground">
              · <UpdatedAgo at={updatedAt} />
            </span>
          </span>
        </div>
      </div>
    </header>
  );
}

function Kpi({
  label,
  value,
  sub,
  valueClass,
}: {
  label: string;
  value: ReactNode;
  sub: ReactNode;
  valueClass?: string;
}) {
  return (
    <div className="min-w-0 rounded-2xl border bg-card px-4 py-3.5">
      <p className="truncate text-xs font-medium text-muted-foreground">{label}</p>
      <p className={cn("num mt-1 truncate text-2xl font-semibold tracking-tight", valueClass)}>
        {value}
      </p>
      <p className="num mt-0.5 truncate text-xs text-muted-foreground">{sub}</p>
    </div>
  );
}

export function KpiRow({ feed, size }: { feed: Feed; size: TradeSize }) {
  const o = feed.overview;
  const closed = feed.strategies.reduce((a, s) => a + s.trades, 0);
  const open = feed.strategies.length
    ? feed.strategies.reduce((a, s) => a + s.open, 0)
    : feed.open.length;
  const total = feed.strategies.length
    ? feed.strategies.reduce((a, s) => a + ((size === 5 ? s.total_pnl5 : s.total_pnl) ?? 0), 0)
    : null;
  const passPct =
    o.safety_passed !== null && o.safety_checked
      ? (o.safety_passed / o.safety_checked) * 100
      : null;
  const ticks = o.ticks_10m;
  const healthClass =
    ticks === null
      ? "text-muted-foreground"
      : ticks >= 8
        ? "text-gain"
        : ticks >= 5
          ? "text-foreground"
          : "text-loss";

  return (
    <div className="grid grid-cols-2 gap-2 sm:gap-3 md:grid-cols-3 xl:grid-cols-6">
      <Kpi
        label="Graduations seen"
        value={fmtInt(o.graduations)}
        sub={`${fmtInt(o.tracking)} tracking · ${fmtInt(o.dead)} dead`}
      />
      <Kpi
        label="Passed full safety"
        value={
          <>
            {fmtInt(o.safety_passed)}{" "}
            <span className="text-sm font-medium text-muted-foreground">
              {fmtShare(passPct, 0)}
            </span>
          </>
        }
        sub={`of ${fmtInt(o.safety_checked)} checked`}
      />
      <Kpi
        label="Paper trades"
        value={
          <>
            {fmtInt(closed)}
            <span className="text-sm font-medium text-muted-foreground"> / {fmtInt(open)}</span>
          </>
        }
        sub="closed / open"
      />
      <Kpi
        label="Total paper P&L"
        value={fmtMoney(total)}
        valueClass={toneClass(total)}
        sub={`all strategies · $${size} per trade`}
      />
      <Kpi
        label="+50% run in 5 min"
        value={fmtShare(o.pct_run50)}
        sub={`+100%: ${fmtShare(o.pct_run100)} · +300%: ${fmtShare(o.pct_run300)}`}
      />
      <Kpi
        label="Bot health"
        value={
          <>
            {ticks === null ? "—" : fmtInt(ticks)}
            <span className="text-sm font-medium text-muted-foreground"> / 10 ticks</span>
          </>
        }
        valueClass={healthClass}
        sub={
          <>
            last 10 min · tick <Ago ts={o.last_tick} />
          </>
        }
      />
    </div>
  );
}

export function LoadingState() {
  return (
    <div className="space-y-3" aria-busy="true" aria-label="Loading the live feed">
      <div className="grid grid-cols-2 gap-2 sm:gap-3 md:grid-cols-3 xl:grid-cols-6">
        {Array.from({ length: 6 }, (_, i) => (
          <div key={i} className="h-[92px] animate-pulse rounded-2xl bg-muted" />
        ))}
      </div>
      <div className="h-64 animate-pulse rounded-3xl bg-muted" />
      <div className="h-80 animate-pulse rounded-3xl bg-muted" />
      <p className="num text-center text-xs text-muted-foreground">
        Connecting to the Solbot feed…
      </p>
    </div>
  );
}

export function FeedDown() {
  return (
    <Panel title="Feed unavailable">
      <div className="px-4 py-12 text-center">
        <p className="text-base font-medium">Can't reach the Solbot feed right now.</p>
        <p className="mx-auto mt-2 max-w-md text-sm text-muted-foreground">
          The dashboard only shows what the bot publishes. It keeps retrying every 10 seconds and
          will fill in as soon as the feed answers.
        </p>
      </div>
    </Panel>
  );
}
