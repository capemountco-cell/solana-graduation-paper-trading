import { EmptyState, Hint, Panel, useSize } from "./primitives";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import {
  DASH,
  fmtInt,
  fmtMoney,
  fmtShare,
  strategyColor,
  strategyName,
  toneClass,
  verdict,
  type Strategy,
  type VerdictTone,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

const VERDICT_CLASS: Record<VerdictTone, string> = {
  good: "border-gain/40 bg-gain/10 text-gain",
  bad: "border-loss/40 bg-loss/10 text-loss",
  neutral: "border-primary/40 bg-primary/10 text-primary",
  muted: "border-border bg-muted text-muted-foreground",
};

const head = "h-9 text-[11px] font-medium tracking-wide text-muted-foreground uppercase whitespace-nowrap";

export function Scorecard({ strategies }: { strategies: Strategy[] }) {
  const size = useSize();
  // The feed reports worst trade, half averages and the 90% range at $10 per trade only.
  const scaled = size === 5;
  const k = scaled ? 0.5 : 1;
  const approx = scaled ? "≈" : "";
  const scale = (v: number | null) => (v === null ? null : v * k);
  const cell = (v: number | null) => (v === null ? DASH : `${approx}${fmtMoney(v)}`);

  return (
    <Panel
      title="Strategy scorecard"
      hint={`Every strategy trades the same graduations. Dollar figures at $${size} per trade.`}
    >
      {strategies.length === 0 ? (
        <EmptyState title="No strategies reported yet" hint="Scores appear once the bot starts trading." />
      ) : (
        <>
          <Table className="min-w-[980px]">
            <TableHeader>
              <TableRow className="hover:bg-transparent">
                <TableHead className={head}>Strategy</TableHead>
                <TableHead className={cn(head, "text-right")}>Trades</TableHead>
                <TableHead className={cn(head, "text-right")}>Coins</TableHead>
                <TableHead className={cn(head, "text-right")}>Win %</TableHead>
                <TableHead className={cn(head, "text-right")}>Avg / trade</TableHead>
                <TableHead className={cn(head, "text-right")}>Total</TableHead>
                <TableHead className={cn(head, "text-right")}>Worst</TableHead>
                <TableHead className={cn(head, "text-right")}>1st half → 2nd half</TableHead>
                <TableHead className={cn(head, "text-right")}>90% range</TableHead>
                <TableHead className={head}>Verdict</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {strategies.map((s) => {
                const v = verdict(s);
                const total = size === 5 ? s.total_pnl5 : s.total_pnl;
                const avg =
                  size === 10
                    ? s.avg_pnl
                    : s.total_pnl5 !== null && s.trades > 0
                      ? s.total_pnl5 / s.trades
                      : null;
                const worst = scale(s.worst);
                const h1 = scale(s.first_half_avg);
                const h2 = scale(s.second_half_avg);
                const lo = scale(s.ci90_low);
                const hi = scale(s.ci90_high);
                return (
                  <TableRow key={s.id} className="num">
                    <TableCell className="py-2.5 font-sans">
                      <Hint content={s.desc || "No description."}>
                        <span className="flex items-center gap-2 whitespace-nowrap">
                          <span
                            className="size-2 shrink-0 rounded-full"
                            style={{ backgroundColor: strategyColor(s.id) }}
                          />
                          <span className="font-medium underline decoration-border decoration-dotted underline-offset-4">
                            {strategyName(s.id, s.name)}
                          </span>
                        </span>
                      </Hint>
                    </TableCell>
                    <TableCell className="py-2.5 text-right whitespace-nowrap">
                      {fmtInt(s.trades)}
                      {s.open > 0 ? (
                        <span className="text-muted-foreground"> +{fmtInt(s.open)}</span>
                      ) : null}
                    </TableCell>
                    <TableCell className="py-2.5 text-right">{fmtInt(s.coins)}</TableCell>
                    <TableCell className="py-2.5 text-right">{fmtShare(s.win_rate)}</TableCell>
                    <TableCell className={cn("py-2.5 text-right", toneClass(avg))}>
                      {fmtMoney(avg)}
                    </TableCell>
                    <TableCell className={cn("py-2.5 text-right font-bold", toneClass(total))}>
                      {fmtMoney(total)}
                    </TableCell>
                    <TableCell className={cn("py-2.5 text-right", toneClass(worst))}>
                      {cell(worst)}
                    </TableCell>
                    <TableCell className="py-2.5 text-right whitespace-nowrap">
                      <span className={toneClass(h1)}>{cell(h1)}</span>
                      <span className="text-muted-foreground"> → </span>
                      <span className={toneClass(h2)}>{cell(h2)}</span>
                    </TableCell>
                    <TableCell className="py-2.5 text-right whitespace-nowrap">
                      {lo === null || hi === null ? (
                        <span className="text-muted-foreground">{DASH}</span>
                      ) : (
                        <>
                          <span className={toneClass(lo)}>{cell(lo)}</span>
                          <span className="text-muted-foreground"> to </span>
                          <span className={toneClass(hi)}>{cell(hi)}</span>
                        </>
                      )}
                    </TableCell>
                    <TableCell className="py-2.5 font-sans">
                      <Hint content={v.why}>
                        <span
                          className={cn(
                            "inline-flex rounded-full border px-2 py-0.5 text-[11px] font-semibold whitespace-nowrap",
                            VERDICT_CLASS[v.tone],
                          )}
                        >
                          {v.label}
                        </span>
                      </Hint>
                    </TableCell>
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
          <p className="border-t px-3 py-2 text-xs text-muted-foreground sm:px-4">
            Trades show closed +open. Averages and the 90% range are dollars per trade.
            {scaled
              ? " Values marked ≈ are the $10 results halved: the feed reports worst trade, half averages and the 90% range at $10 only."
              : ""}
          </p>
        </>
      )}
    </Panel>
  );
}
