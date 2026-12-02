import { AnimatePresence, motion } from "framer-motion";

import {
  Ago,
  EmptyState,
  Held,
  Panel,
  StrategyChip,
  useNewIds,
  useSize,
} from "./primitives";
import {
  DASH,
  fmtInt,
  fmtMoney,
  fmtPct,
  fmtUsd,
  toneClass,
  type OpenPosition,
  type Trade,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

const STATUS_LABEL: Record<string, string> = {
  pending_entry: "entering",
  pending_exit: "exiting",
};

function StatusTag({ status }: { status: string }) {
  const label = STATUS_LABEL[status];
  if (!label) return null;
  return (
    <span className="rounded-sm border border-primary/40 px-1 text-[10px] leading-4 font-medium text-primary uppercase">
      {label}
    </span>
  );
}

const th = "px-3 py-2 text-left text-[11px] font-medium tracking-wide text-muted-foreground uppercase";

export function OpenPositions({ positions }: { positions: OpenPosition[] }) {
  const fresh = useNewIds(positions.map((p) => p.id));
  return (
    <Panel
      title="Open positions"
      hint="Simulated positions the bot is holding right now."
      right={`${fmtInt(positions.length)} open`}
    >
      {positions.length === 0 ? (
        <EmptyState
          title="No open positions"
          hint="The bot is flat. New paper positions show up here the moment a strategy enters."
        />
      ) : (
        <>
          {/* Table from tablet up */}
          <div className="hidden max-h-[460px] overflow-auto md:block">
            <table className="w-full min-w-[640px] text-sm">
              <thead className="sticky top-0 z-10 bg-card">
                <tr className="border-b">
                  <th className={th}>Token</th>
                  <th className={th}>Strategy</th>
                  <th className={cn(th, "text-right")}>Leg</th>
                  <th className={cn(th, "text-right")}>Conf</th>
                  <th className={cn(th, "text-right")}>Held</th>
                  <th className={cn(th, "text-right")}>Unrealized</th>
                  <th className={cn(th, "text-right")}>Liquidity</th>
                </tr>
              </thead>
              <tbody>
                <AnimatePresence initial={false}>
                  {positions.map((p) => (
                    <motion.tr
                      key={p.id}
                      initial={{ opacity: 0 }}
                      animate={{ opacity: 1 }}
                      exit={{ opacity: 0 }}
                      data-new={fresh.has(p.id) ? "true" : undefined}
                      className={cn(
                        "border-b last:border-0 hover:bg-muted/50",
                        fresh.has(p.id) && "flash-new",
                      )}
                    >
                      <td className="px-3 py-2">
                        <span className="flex items-center gap-2">
                          <span className="font-semibold">{p.symbol}</span>
                          <StatusTag status={p.status} />
                        </span>
                      </td>
                      <td className="px-3 py-2">
                        <StrategyChip id={p.strategy} />
                      </td>
                      <td className="num px-3 py-2 text-right text-muted-foreground">
                        {p.leg === null ? DASH : fmtInt(p.leg)}
                      </td>
                      <td className="num px-3 py-2 text-right">
                        {p.conf === null ? DASH : fmtInt(p.conf)}
                      </td>
                      <td className="num px-3 py-2 text-right">
                        <Held since={p.entry_ts} />
                      </td>
                      <td className={cn("num px-3 py-2 text-right font-medium", toneClass(p.unreal_pct))}>
                        {fmtPct(p.unreal_pct)}
                      </td>
                      <td className="num px-3 py-2 text-right text-muted-foreground">
                        {fmtUsd(p.liq)}
                      </td>
                    </motion.tr>
                  ))}
                </AnimatePresence>
              </tbody>
            </table>
          </div>

          {/* Cards on phones */}
          <ul className="max-h-[460px] divide-y overflow-y-auto md:hidden">
            <AnimatePresence initial={false}>
              {positions.map((p) => (
                <motion.li
                  key={p.id}
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                  exit={{ opacity: 0 }}
                  className={cn("px-3 py-2.5", fresh.has(p.id) && "flash-new")}
                >
                  <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3">
                    <div className="flex min-w-0 items-center gap-2">
                      <span className="truncate font-semibold">{p.symbol}</span>
                      <StatusTag status={p.status} />
                    </div>
                    <span className={cn("num text-base font-bold", toneClass(p.unreal_pct))}>
                      {fmtPct(p.unreal_pct)}
                    </span>
                  </div>
                  <div className="mt-1.5 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3">
                    <div className="min-w-0">
                      <StrategyChip id={p.strategy} />
                    </div>
                    <span className="num text-xs">
                      <span className="text-muted-foreground">held </span>
                      <Held since={p.entry_ts} />
                    </span>
                  </div>
                  <p className="num mt-1.5 text-xs text-muted-foreground">
                    leg {p.leg === null ? DASH : fmtInt(p.leg)} · conf{" "}
                    {p.conf === null ? DASH : fmtInt(p.conf)} · liq {fmtUsd(p.liq)}
                  </p>
                </motion.li>
              ))}
            </AnimatePresence>
          </ul>
        </>
      )}
    </Panel>
  );
}

export function TradeFeed({ trades }: { trades: Trade[] }) {
  const size = useSize();
  const fresh = useNewIds(trades.map((t) => t.id));
  return (
    <Panel
      title="Trade feed"
      hint="Closed paper trades, newest first."
      right={`last ${fmtInt(trades.length)}`}
    >
      {trades.length === 0 ? (
        <EmptyState
          title="No closed trades yet"
          hint="Each simulated trade lands here as soon as it exits."
        />
      ) : (
        <ul className="max-h-[460px] divide-y overflow-x-hidden overflow-y-auto">
          <AnimatePresence initial={false}>
            {trades.map((t) => {
              const usd = size === 5 ? t.pnl5 : t.pnl10;
              return (
                <motion.li
                  key={t.id}
                  layout="position"
                  initial={{ opacity: 0, x: -24, height: 0 }}
                  animate={{ opacity: 1, x: 0, height: "auto" }}
                  exit={{ opacity: 0 }}
                  transition={{ duration: 0.35, ease: "easeOut" }}
                  className={cn("overflow-hidden", fresh.has(t.id) && "flash-new")}
                >
                  <div className="px-3 py-2 sm:px-4">
                    <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3">
                      <div className="flex min-w-0 items-center gap-2">
                        <span className="shrink-0 font-semibold">{t.symbol}</span>
                        <StrategyChip id={t.strategy} className="min-w-0" />
                      </div>
                      <div className="num flex items-baseline gap-2.5 text-sm">
                        <span className={cn("font-bold", toneClass(t.pnl_pct))}>
                          {fmtPct(t.pnl_pct)}
                        </span>
                        <span className={cn("w-[4.5rem] text-right", toneClass(usd))}>
                          {fmtMoney(usd)}
                        </span>
                      </div>
                    </div>
                    <div className="mt-1 grid grid-cols-[minmax(0,1fr)_auto] gap-3 text-xs text-muted-foreground">
                      <span className="truncate">{t.exit_reason ?? DASH}</span>
                      <span className="num">
                        <Ago ts={t.exit_ts} />
                      </span>
                    </div>
                  </div>
                </motion.li>
              );
            })}
          </AnimatePresence>
        </ul>
      )}
    </Panel>
  );
}
