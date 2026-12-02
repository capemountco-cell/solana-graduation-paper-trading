import { EmptyState, Panel, StrategyChip, useSize } from "./primitives";
import { Progress } from "@/components/ui/progress";
import {
  BACKTEST_MIN_TRADES,
  DASH,
  fmtDateTime,
  fmtInt,
  fmtMoney,
  fmtPct,
  fmtShare,
  pickBacktests,
  toneClass,
  type Backfill,
  type BacktestRow,
  type TradeSize,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

function Half({
  row,
  size,
  counts,
}: {
  row: BacktestRow | null;
  size: TradeSize;
  counts: boolean;
}) {
  const total = row ? (size === 5 ? row.total5 : row.total10) : null;
  return (
    <div
      className={cn(
        "min-w-0 rounded-md border p-3",
        counts ? "border-primary/50 bg-primary/5" : "bg-background/60 opacity-80",
      )}
    >
      <p className="text-[11px] font-semibold tracking-wide uppercase">
        {counts ? (
          <span className="text-primary">Test half · the only numbers that count</span>
        ) : (
          <span className="text-muted-foreground">Train half · used to pick the config</span>
        )}
      </p>
      {row === null ? (
        <p className="mt-2 text-xs text-muted-foreground">No test-half result for this config yet.</p>
      ) : (
        <dl className="num mt-2 grid grid-cols-2 gap-x-3 gap-y-1.5 text-xs">
          <dt className="font-sans text-muted-foreground">Trades / coins</dt>
          <dd className="text-right">
            {fmtInt(row.trades)} / {fmtInt(row.coins)}
          </dd>
          <dt className="font-sans text-muted-foreground">Win %</dt>
          <dd className="text-right">{fmtShare(row.win_pct)}</dd>
          <dt className="font-sans text-muted-foreground">Avg / trade ($10)</dt>
          <dd className={cn("text-right", toneClass(row.avg10))}>{fmtMoney(row.avg10)}</dd>
          <dt className="font-sans text-muted-foreground">Total (${size})</dt>
          <dd className={cn("text-right font-bold", toneClass(total))}>{fmtMoney(total)}</dd>
          <dt className="font-sans text-muted-foreground">90% range</dt>
          <dd className="text-right">
            {row.ci_lo === null || row.ci_hi === null
              ? DASH
              : `${fmtMoney(row.ci_lo)} to ${fmtMoney(row.ci_hi)}`}
          </dd>
          <dt className="font-sans text-muted-foreground">Worst trade</dt>
          <dd className={cn("text-right", toneClass(row.worst))}>{fmtMoney(row.worst)}</dd>
          <dt className="font-sans text-muted-foreground">Median return</dt>
          <dd className={cn("text-right", toneClass(row.median_ret_pct))}>
            {fmtPct(row.median_ret_pct)}
          </dd>
        </dl>
      )}
    </div>
  );
}

export function Backtest({ backfill, rows }: { backfill: Backfill; rows: BacktestRow[] }) {
  const size = useSize();
  const picks = pickBacktests(rows);
  const done = backfill.candles_done;
  const tokens = backfill.tokens;
  const pct = done !== null && tokens ? Math.min(100, (done / tokens) * 100) : 0;

  return (
    <Panel
      title="Historical backtest"
      hint="The same strategies replayed over the last 7 days of graduations."
    >
      <div className="space-y-4 p-3 sm:p-4">
        <div>
          <div className="mb-1.5 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
            <p className="text-sm font-medium">Backfill progress</p>
            <p className="num text-sm">
              {fmtInt(done)} <span className="text-muted-foreground">/ {fmtInt(tokens)} tokens</span>{" "}
              <span className="text-primary">{fmtShare(done !== null && tokens ? pct : null, 0)}</span>
            </p>
          </div>
          <Progress value={pct} className="h-2" aria-label="Backfill progress" />
          <p className="num mt-2 text-xs text-muted-foreground">
            {fmtDateTime(backfill.oldest)} → {fmtDateTime(backfill.newest)} ·{" "}
            {fmtInt(backfill.with_pool)} with a pool · {fmtInt(backfill.candles_pending)} pending ·{" "}
            {fmtInt(backfill.candles)} candles ·{" "}
            {backfill.discovery_done ? "discovery finished" : "discovery still running"}
          </p>
        </div>

        {rows.length === 0 ? (
          <EmptyState title="Backtest runs once the 7-day backfill finishes." />
        ) : (
          <>
            <p className="rounded-md border border-primary/40 bg-primary/5 px-3 py-2 text-xs leading-relaxed">
              For each strategy, the config with the best average on the{" "}
              <strong>train</strong> half (at least {BACKTEST_MIN_TRADES} trades) is picked, then
              shown next to its result on the unseen <strong>test</strong> half.{" "}
              <strong className="text-primary">Only the test-half numbers count</strong>: the train
              numbers are flattering by construction.
            </p>
            <ul className="grid gap-3 lg:grid-cols-2">
              {picks.map((p) => (
                <li key={p.strategy} className="min-w-0 rounded-md border p-3">
                  <div className="mb-2 flex flex-wrap items-center gap-x-3 gap-y-1">
                    <StrategyChip id={p.strategy} />
                    {p.train ? (
                      <code className="num min-w-0 text-[11px] break-all text-muted-foreground">
                        {p.train.cfg}
                      </code>
                    ) : null}
                  </div>
                  {p.train === null ? (
                    <p className="text-xs text-muted-foreground">
                      No config reached {BACKTEST_MIN_TRADES} trades on the train half yet.
                    </p>
                  ) : (
                    <div className="grid gap-2 sm:grid-cols-2">
                      <Half row={p.train} size={size} counts={false} />
                      <Half row={p.test} size={size} counts />
                    </div>
                  )}
                </li>
              ))}
            </ul>
          </>
        )}
      </div>
    </Panel>
  );
}

export function HowItWorks() {
  return (
    <footer className="rounded-lg border bg-card px-3 py-4 sm:px-4">
      <h2 className="text-sm font-semibold tracking-wide uppercase">How it works</h2>
      <ul className="mt-2 grid gap-x-8 gap-y-1.5 text-xs leading-relaxed text-muted-foreground md:grid-cols-3">
        <li>
          <span className="text-foreground">Fills.</span> Every simulated buy and sell fills on the
          next price update after the signal, never at the price that triggered it.
        </li>
        <li>
          <span className="text-foreground">Costs.</span> Each side pays a 1% fee, 0.5% slippage,
          price impact for the pool's size and a network fee.
        </li>
        <li>
          <span className="text-foreground">Not advice.</span> This is a paper-trading research
          experiment with no real money. Nothing here is financial advice.
        </li>
      </ul>
    </footer>
  );
}
