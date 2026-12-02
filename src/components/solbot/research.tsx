import { Ago, Bar, EmptyState, Panel, SafetyPill } from "./primitives";
import {
  DASH,
  fmtInt,
  fmtMinutes,
  fmtPct,
  fmtShare,
  fmtUsd,
  toneClass,
  type BaseRow,
  type FailRow,
  type Mover,
  type TimingRow,
  type Token,
} from "@/lib/solbot";
import { cn } from "@/lib/utils";

function Sparkline({ points, up }: { points: Array<[number, number]>; up: boolean }) {
  const pts = points.filter((p) => p[1] > 0);
  const first = pts[0];
  if (!first || pts.length < 2) {
    return (
      <div className="grid h-10 place-items-center rounded-sm bg-muted/40 text-[10px] text-muted-foreground">
        no price history yet
      </div>
    );
  }
  // Log scale: memecoin prices move by orders of magnitude.
  const W = 100;
  const H = 32;
  const pad = 2;
  let x0 = first[0];
  let x1 = first[0];
  let y0 = Math.log10(first[1]);
  let y1 = y0;
  for (const [t, px] of pts) {
    const y = Math.log10(px);
    if (t < x0) x0 = t;
    if (t > x1) x1 = t;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
  }
  const d = pts
    .map(([t, px], i) => {
      const x = x1 === x0 ? 0 : ((t - x0) / (x1 - x0)) * W;
      const y = y1 === y0 ? H / 2 : H - pad - ((Math.log10(px) - y0) / (y1 - y0)) * (H - 2 * pad);
      return `${i === 0 ? "M" : "L"}${x.toFixed(2)},${y.toFixed(2)}`;
    })
    .join(" ");
  return (
    <svg
      viewBox={`0 0 ${W} ${H}`}
      preserveAspectRatio="none"
      className={cn("block h-10 w-full", up ? "text-gain" : "text-loss")}
      role="img"
      aria-label={up ? "Price trend: up" : "Price trend: down"}
    >
      <path
        d={d}
        fill="none"
        stroke="currentColor"
        strokeWidth={1.5}
        strokeLinejoin="round"
        vectorEffect="non-scaling-stroke"
      />
    </svg>
  );
}

function DeadTag({ status }: { status: string | null }) {
  if (status !== "dead") return null;
  return (
    <span className="rounded-sm border px-1 text-[10px] leading-4 text-muted-foreground uppercase">
      dead
    </span>
  );
}

export function Graduations({ tokens }: { tokens: Token[] }) {
  return (
    <Panel
      title="New graduations"
      hint="Latest tokens to graduate from Pump.fun, with price since graduation (log scale)."
      right={`${fmtInt(tokens.length)} shown`}
    >
      {tokens.length === 0 ? (
        <EmptyState
          title="No graduations seen yet"
          hint="Tokens appear here seconds after they graduate."
        />
      ) : (
        <ul className="grid grid-cols-2 gap-2 p-3 sm:grid-cols-3 sm:gap-3 sm:p-4 lg:grid-cols-4 xl:grid-cols-5">
          {tokens.map((t) => {
            const up = (t.change_pct ?? 0) >= 0;
            return (
              <li
                key={t.mint}
                className={cn(
                  "min-w-0 rounded-md border bg-background/60 p-2.5",
                  t.status === "dead" && "opacity-60",
                )}
              >
                <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2">
                  <div className="flex min-w-0 items-center gap-1.5">
                    <span className="truncate text-sm font-semibold">{t.symbol}</span>
                    <DeadTag status={t.status} />
                  </div>
                  <span className="num text-[11px] text-muted-foreground">
                    <Ago ts={t.grad_ts} />
                  </span>
                </div>
                <div className="my-2">
                  <Sparkline points={t.spark} up={up} />
                </div>
                <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2">
                  <span className={cn("num text-base font-bold", toneClass(t.change_pct))}>
                    {fmtPct(t.change_pct)}
                  </span>
                  <SafetyPill safety={t.safety} reasons={t.reasons} />
                </div>
                <dl className="num mt-2 grid grid-cols-2 gap-x-2 text-[11px]">
                  <div className="min-w-0">
                    <dt className="font-sans text-muted-foreground">Best 5m run</dt>
                    <dd className={cn("truncate", toneClass(t.best5_pct))}>{fmtPct(t.best5_pct)}</dd>
                  </div>
                  <div className="min-w-0 text-right">
                    <dt className="font-sans text-muted-foreground">Liquidity</dt>
                    <dd className="truncate">{fmtUsd(t.last_liq)}</dd>
                  </div>
                </dl>
              </li>
            );
          })}
        </ul>
      )}
    </Panel>
  );
}

export function Movers({ movers }: { movers: Mover[] }) {
  return (
    <Panel title="Biggest 5-minute runs" hint="Largest price run-ups inside any 5-minute window.">
      {movers.length === 0 ? (
        <EmptyState title="No big runs recorded yet" hint="The strongest 5-minute moves will rank here." />
      ) : (
        <ol className="max-h-[420px] divide-y overflow-y-auto">
          {movers.map((m, i) => (
            <li key={m.mint} className="px-3 py-2 sm:px-4">
              <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3">
                <div className="flex min-w-0 items-center gap-2">
                  <span className="num w-5 shrink-0 text-xs text-muted-foreground">{i + 1}</span>
                  <span className="truncate font-semibold">{m.symbol}</span>
                  <DeadTag status={m.status} />
                </div>
                <span className={cn("num text-base font-bold", toneClass(m.best5_pct))}>
                  {fmtPct(m.best5_pct)}
                </span>
              </div>
              <div className="mt-1 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3 pl-7">
                <p className="num truncate text-xs text-muted-foreground">
                  {m.best5_min === null ? DASH : `${fmtMinutes(m.best5_min)} after grad`} · liq{" "}
                  {fmtUsd(m.last_liq)}
                  {m.honeypot_ok === null ? "" : m.honeypot_ok ? " · sellable" : " · honeypot"}
                </p>
                <SafetyPill safety={m.safety} />
              </div>
            </li>
          ))}
        </ol>
      )}
    </Panel>
  );
}

const th = "px-3 py-2 text-[11px] font-medium tracking-wide text-muted-foreground uppercase whitespace-nowrap";

function BarCell({
  value,
  max,
  label,
  barClass,
}: {
  value: number | null;
  max: number;
  label: string;
  barClass: string;
}) {
  return (
    <td className="px-3 py-2">
      <div className="flex min-w-[84px] items-center gap-2">
        <span className="num w-11 shrink-0 text-right">{label}</span>
        <Bar value={value} max={max} className={barClass} />
      </div>
    </td>
  );
}

export function Timing({ timing }: { timing: TimingRow[] }) {
  const max = Math.max(1, ...timing.map((t) => t.runs50 ?? 0));
  const any = timing.some((t) => (t.tokens ?? 0) > 0);
  return (
    <Panel
      title="When big runs happen"
      hint="Time after graduation of each token's best 5-minute run."
    >
      {timing.length === 0 || !any ? (
        <EmptyState title="Not enough runs yet" hint="This fills in as tokens have time to make their move." />
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full min-w-[460px] text-sm">
            <thead>
              <tr className="border-b">
                <th className={cn(th, "text-left")}>Window</th>
                <th className={cn(th, "text-right")}>Tokens</th>
                <th className={cn(th, "text-left")}>Ran +50%</th>
                <th className={cn(th, "text-left")}>Ran +100%</th>
                <th className={cn(th, "text-left")}>Ran +300%</th>
              </tr>
            </thead>
            <tbody>
              {timing.map((t) => (
                <tr key={t.window} className="border-b last:border-0">
                  <td className="num px-3 py-2 whitespace-nowrap">{t.window}</td>
                  <td className="num px-3 py-2 text-right text-muted-foreground">{fmtInt(t.tokens)}</td>
                  <BarCell value={t.runs50} max={max} label={fmtInt(t.runs50)} barClass="bg-gain/60" />
                  <BarCell value={t.runs100} max={max} label={fmtInt(t.runs100)} barClass="bg-gain/80" />
                  <BarCell value={t.runs300} max={max} label={fmtInt(t.runs300)} barClass="bg-gain" />
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </Panel>
  );
}

export function BaseRates({ base }: { base: BaseRow[] }) {
  return (
    <Panel
      title="What happens after graduation"
      hint="Base rates across every token tracked, measured from the graduation price."
    >
      {base.length === 0 ? (
        <EmptyState title="No base rates yet" hint="Needs tokens that have been tracked for at least 5 minutes." />
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full min-w-[560px] text-sm">
            <thead>
              <tr className="border-b">
                <th className={cn(th, "text-left")}>After</th>
                <th className={cn(th, "text-right")}>Tokens</th>
                <th className={cn(th, "text-right")}>Median change</th>
                <th className={cn(th, "text-left")}>Died</th>
                <th className={cn(th, "text-left")}>Halved</th>
                <th className={cn(th, "text-left")}>Doubled</th>
              </tr>
            </thead>
            <tbody>
              {base.map((r, i) => (
                <tr key={r.minutes ?? `row-${i}`} className="border-b last:border-0">
                  <td className="num px-3 py-2 font-medium whitespace-nowrap">{fmtMinutes(r.minutes)}</td>
                  <td className="num px-3 py-2 text-right text-muted-foreground">{fmtInt(r.tokens)}</td>
                  <td className={cn("num px-3 py-2 text-right", toneClass(r.median_pct))}>
                    {fmtPct(r.median_pct)}
                  </td>
                  <BarCell value={r.died_pct} max={100} label={fmtShare(r.died_pct, 0)} barClass="bg-loss" />
                  <BarCell value={r.halved_pct} max={100} label={fmtShare(r.halved_pct, 0)} barClass="bg-loss/60" />
                  <BarCell value={r.doubled_pct} max={100} label={fmtShare(r.doubled_pct, 0)} barClass="bg-gain" />
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </Panel>
  );
}

export function FailReasons({ fails }: { fails: FailRow[] }) {
  const max = Math.max(1, ...fails.map((f) => f.tokens));
  return (
    <Panel title="Why tokens fail safety" hint="A token can fail for more than one reason.">
      {fails.length === 0 ? (
        <EmptyState title="No safety failures recorded" hint="Reasons show up once tokens have been checked." />
      ) : (
        <ul className="space-y-2.5 p-3 sm:p-4">
          {fails.map((f) => (
            <li key={f.reason}>
              <div className="mb-1 grid grid-cols-[minmax(0,1fr)_auto] gap-3 text-sm">
                <span className="truncate">{f.reason}</span>
                <span className="num text-muted-foreground">{fmtInt(f.tokens)}</span>
              </div>
              <Bar value={f.tokens} max={max} className="bg-primary/70" />
            </li>
          ))}
        </ul>
      )}
    </Panel>
  );
}
