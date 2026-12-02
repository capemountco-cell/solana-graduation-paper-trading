import { Ago, Panel } from "./primitives";
import { fmtInt, fmtMoney, fmtShare, fmtUsd, toneClass, type Feed, type TradeSize } from "@/lib/solbot";
import { useNow } from "@/lib/use-now";
import { cn } from "@/lib/utils";
import type { ReactNode } from "react";

function UpdatedAgo({ at }: { at: number }) {
  const now = useNow();
  if (!at || !now) return <>connecting…</>;
  return <>updated {Math.max(0, now - Math.floor(at / 1000))}s ago</>;
}

export function SizeToggle({
  size,
  onChange,
}: {
  size: TradeSize;
  onChange: (size: TradeSize) => void;
}) {
  return (
    <div className="flex items-center gap-2">
      <span className="text-[11px] tracking-wide text-muted-foreground uppercase">Per trade</span>
      <div role="group" aria-label="Trade size" className="flex rounded-md border bg-muted p-0.5">
        {([5, 10] as const).map((s) => (
          <button
            key={s}
            type="button"
            aria-pressed={size === s}
            onClick={() => onChange(s)}
            className={cn(
              "num rounded-sm px-3 py-1 text-sm font-medium transition-colors focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden",
              size === s
                ? "bg-primary text-primary-foreground"
                : "text-muted-foreground hover:text-foreground",
            )}
          >
            ${s}
          </button>
        ))}
      </div>
    </div>
  );
}

export function Header({
  solUsd,
  updatedAt,
  isError,
  size,
  onSize,
}: {
  solUsd: number | null;
  updatedAt: number;
  isError: boolean;
  size: TradeSize;
  onSize: (size: TradeSize) => void;
}) {
  return (
    <header className="sticky top-0 z-30 border-b bg-background/90 backdrop-blur-md">
      <div className="mx-auto flex max-w-[1500px] flex-col gap-2 px-3 py-2.5 sm:px-6 md:flex-row md:items-center md:justify-between">
        <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3 md:flex md:gap-4">
          <div className="flex min-w-0 items-center gap-3">
            <h1 className="truncate text-lg font-bold tracking-tight">
              Solbot <span className="text-primary">Live</span>
            </h1>
            <div className="flex shrink-0 items-center gap-1.5">
              <span className="relative flex size-2">
                {!isError ? (
                  <span className="absolute inline-flex size-full animate-ping rounded-full bg-gain opacity-70" />
                ) : null}
                <span
                  className={cn(
                    "relative inline-flex size-2 rounded-full",
                    isError ? "bg-loss" : "bg-gain",
                  )}
                />
              </span>
              <span
                className={cn(
                  "num text-[11px] font-bold tracking-widest",
                  isError ? "text-loss" : "text-gain",
                )}
              >
                {isError ? "RETRYING" : "LIVE"}
              </span>
            </div>
          </div>
          <span className="num shrink-0 text-xs text-muted-foreground md:order-last">
            <UpdatedAgo at={updatedAt} />
          </span>
        </div>
        <div className="flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
          <span className="rounded-full border border-primary/40 bg-primary/10 px-2.5 py-0.5 text-[11px] font-medium text-primary">
            Paper trading only · no real money
          </span>
          <span className="num text-sm">
            <span className="text-muted-foreground">SOL </span>
            <span className="font-medium">{fmtUsd(solUsd, 2)}</span>
          </span>
          <SizeToggle size={size} onChange={onSize} />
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
    <div className="min-w-0 rounded-lg border bg-card px-3 py-3 sm:px-4">
      <p className="truncate text-[11px] tracking-wide text-muted-foreground uppercase">{label}</p>
      <p className={cn("num mt-1 truncate text-xl font-bold sm:text-2xl", valueClass)}>{value}</p>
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
    o.safety_passed !== null && o.safety_checked ? (o.safety_passed / o.safety_checked) * 100 : null;
  const ticks = o.ticks_10m;
  const healthClass =
    ticks === null ? "text-muted-foreground" : ticks >= 8 ? "text-gain" : ticks >= 5 ? "text-primary" : "text-loss";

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
            <span className="text-sm font-medium text-muted-foreground">{fmtShare(passPct, 0)}</span>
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
          <div key={i} className="h-[92px] animate-pulse rounded-lg border bg-card" />
        ))}
      </div>
      <div className="h-64 animate-pulse rounded-lg border bg-card" />
      <div className="h-80 animate-pulse rounded-lg border bg-card" />
      <p className="num text-center text-xs text-muted-foreground">Connecting to the Solbot feed…</p>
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
