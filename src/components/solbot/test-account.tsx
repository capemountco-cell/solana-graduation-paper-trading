import { Ago, EmptyState, Panel } from "./primitives";
import {
  DASH,
  execBalance,
  fmtMoney,
  fmtPct,
  fmtShare,
  fmtUsd,
  strategyName,
  toneClass,
  type ExecAccount,
  type ExecTrade,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

function Stat({ label, value, tone }: { label: string; value: string; tone?: string }) {
  return (
    <div className="rounded-2xl bg-muted px-3 py-2.5">
      <p className="text-[11px] font-medium text-muted-foreground">{label}</p>
      <p className={cn("num mt-0.5 text-lg font-semibold", tone)}>{value}</p>
    </div>
  );
}

const th =
  "px-3 py-2 text-left text-[11px] font-medium tracking-wide text-muted-foreground uppercase";

/** The test account: real Jupiter quotes for every signal of the mirrored strategy, paired with the paper trade. */
export function TestAccount({ exec, trades }: { exec: ExecAccount | null; trades: ExecTrade[] }) {
  if (!exec) return null;
  const balance = execBalance(exec);
  const gap =
    exec.paper_pnl_same_trades !== null && exec.pnl_on_paired !== null
      ? exec.pnl_on_paired - exec.paper_pnl_same_trades
      : null;
  const live = exec.mode === "live";
  return (
    <Panel
      title={`$${exec.bankroll_usd ?? 50} test account`}
      hint={
        live
          ? "Real money: real swaps through Jupiter, mirroring one strategy."
          : "Fake money priced with real Jupiter quotes: what a real buy and sell of the same size would have returned, network fees included. No wallet, no real money."
      }
      right={
        <span
          className={cn(
            "rounded-full px-2.5 py-1 text-[11px] font-semibold",
            live ? "bg-loss/10 text-loss" : "bg-muted text-muted-foreground",
          )}
        >
          {live ? "Live · real money" : "Dry run · fake money"}
        </span>
      }
    >
      <div className="space-y-4 p-3 sm:p-4">
        <p className="text-sm text-muted-foreground">
          Mirrors{" "}
          <span className="font-medium text-foreground">{strategyName(exec.strategy ?? "")}</span>{" "}
          {exec.size_pct !== null
            ? `with ${fmtShare(exec.size_pct * 100, 0)} of the balance per trade`
            : `at $${exec.size_usd ?? 5} a trade`}
          , at most {exec.max_open ?? 2} at once. Last run <Ago ts={exec.last_run} />.
        </p>
        <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
          <Stat
            label="Balance"
            value={fmtUsd(balance, 2)}
            tone={toneClass((exec.pnl_usd ?? 0) || null)}
          />
          <Stat label="P&L" value={fmtMoney(exec.pnl_usd)} tone={toneClass(exec.pnl_usd)} />
          <Stat
            label="Trades · win"
            value={`${exec.trades ?? 0} · ${exec.trades ? Math.round(((exec.wins ?? 0) / exec.trades) * 100) + "%" : DASH}`}
          />
          <Stat label="Real quotes vs paper" value={fmtMoney(gap)} tone={toneClass(gap)} />
        </div>
        {trades.length === 0 ? (
          <EmptyState
            title="No test trades yet"
            hint="Each new momentum signal is bought here at Jupiter's real quote, then sold when the paper trade exits."
          />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[520px] text-sm">
              <thead>
                <tr className="border-b">
                  <th className={th}>Token</th>
                  <th className={th}>Status</th>
                  <th className={cn(th, "text-right")}>Real quotes</th>
                  <th className={cn(th, "text-right")}>Paper</th>
                  <th className={cn(th, "text-right")}>Buy impact</th>
                  <th className={th}>Exit</th>
                </tr>
              </thead>
              <tbody>
                {trades.slice(0, 12).map((t) => (
                  <tr key={t.id} className="border-b last:border-0">
                    <td className="px-3 py-2 font-semibold">{t.symbol}</td>
                    <td className="px-3 py-2 text-muted-foreground">{t.status}</td>
                    <td
                      className={cn("num px-3 py-2 text-right font-medium", toneClass(t.pnl_usd))}
                    >
                      {fmtMoney(t.pnl_usd)}
                    </td>
                    <td className={cn("num px-3 py-2 text-right", toneClass(t.paper_pnl_usd))}>
                      {fmtMoney(t.paper_pnl_usd)}
                    </td>
                    <td className="num px-3 py-2 text-right text-muted-foreground">
                      {fmtPct(t.buy_impact_pct, 2)}
                    </td>
                    <td className="max-w-[12rem] truncate px-3 py-2 text-xs text-muted-foreground">
                      {t.exit_reason ?? DASH}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </Panel>
  );
}
