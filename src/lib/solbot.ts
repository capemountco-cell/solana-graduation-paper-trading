// Solbot Live data layer: the app reads one public JSON feed and nothing else.
// Many numeric fields arrive as strings (Postgres bigint/numeric), so every
// field goes through num() here and components only ever see number | null.
import { keepPreviousData, queryOptions } from "@tanstack/react-query";

export const FEED_URL = "https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-api";
export const POLL_MS = 10_000;

export type TradeSize = 5 | 10;
type N = number | null;

export interface Overview {
  generated: N;
  started: N;
  sol_usd: N;
  graduations: N;
  tracking: N;
  dead: N;
  safety_checked: N;
  safety_passed: N;
  honeypot_ok: N;
  pct_run50: N;
  pct_run100: N;
  pct_run300: N;
  last_tick: N;
  ticks_10m: N;
}
export interface Strategy {
  id: string;
  ord: number;
  name: string;
  desc: string;
  trades: number;
  open: number;
  coins: N;
  win_rate: N;
  total_pnl: N;
  total_pnl5: N;
  avg_pnl: N;
  worst: N;
  best: N;
  profit_factor: N;
  first_half_avg: N;
  second_half_avg: N;
  ci90_low: N;
  ci90_high: N;
  equity: N;
  equity5: N;
  /** false when the strategy is paused: it opens no new paper trades. */
  active: boolean;
  /** true for the strategies the home view focuses on; the rest keep paper trading in the background. */
  focus: boolean;
}
export interface EquityPoint {
  strategy: string;
  ts: number;
  equity: N;
  equity5: N;
}
export interface OpenPosition {
  id: string;
  strategy: string;
  symbol: string;
  mint: string;
  leg: N;
  status: string;
  conf: N;
  entry_ts: N;
  entry_px: N;
  last_px: N;
  liq: N;
  unreal_pct: N;
}
export interface Trade {
  id: string;
  strategy: string;
  symbol: string;
  mint: string;
  leg: N;
  conf: N;
  entry_ts: N;
  exit_ts: N;
  pnl5: N;
  pnl10: N;
  pnl_pct: N;
  peak_pct: N;
  trough_pct: N;
  exit_reason: string | null;
}
export type Safety = "pass" | "fail" | "pending";
export interface Token {
  mint: string;
  symbol: string;
  grad_ts: N;
  change_pct: N;
  best5_pct: N;
  last_liq: N;
  status: string | null;
  safety: Safety;
  reasons: string | null;
  spark: Array<[number, number]>;
}
export interface Mover {
  mint: string;
  symbol: string;
  grad_ts: N;
  best5_pct: N;
  best5_min: N;
  safety: Safety;
  honeypot_ok: boolean | null;
  last_liq: N;
  status: string | null;
}
export interface TimingRow {
  window: string;
  tokens: N;
  runs50: N;
  runs100: N;
  runs300: N;
}
export interface BaseRow {
  minutes: N;
  tokens: N;
  median_pct: N;
  died_pct: N;
  halved_pct: N;
  doubled_pct: N;
}
export interface FailRow {
  reason: string;
  tokens: number;
}
export interface Backfill {
  tokens: N;
  oldest: N;
  newest: N;
  with_pool: N;
  candles_done: N;
  candles_pending: N;
  candles: N;
  discovery_done: boolean;
}
export interface BacktestRow {
  run: string | null;
  strategy: string;
  cfg: string;
  half: string;
  trades: N;
  coins: N;
  win_pct: N;
  avg10: N;
  total10: N;
  total5: N;
  ci_lo: N;
  ci_hi: N;
  worst: N;
  median_ret_pct: N;
}
/** The fake-money test account: mirrors one strategy on real Jupiter quotes. */
export interface ExecAccount {
  strategy: string | null;
  mode: "dry" | "live";
  armed: boolean;
  last_run: number | null;
  bankroll_usd: N;
  size_usd: N;
  trades: N;
  wins: N;
  open: N;
  failed: N;
  pnl_usd: N;
  paper_pnl_same_trades: N;
  pnl_on_paired: N;
  avg_buy_impact_pct: N;
  /** share of the balance each trade uses (0.2 = 20%); null when the account trades a fixed size */
  size_pct: N;
  max_open: N;
}
/** The live account (real money, off until armed): the wallet's public address and on-chain value, never keys. */
export interface LiveAccount {
  armed: boolean;
  last_run: number | null;
  deposit_usd: N;
  wallet_usd: N;
  wallet_address: string | null;
  sol_usd: N;
  trades: N;
  wins: N;
  open: N;
  failed: N;
  pnl_usd: N;
}
export interface ExecTrade {
  id: number;
  symbol: string;
  mint: string;
  status: string;
  buy_ts: N;
  sell_ts: N;
  size_usd: N;
  pnl_usd: N;
  paper_pnl_usd: N;
  buy_impact_pct: N;
  sell_impact_pct: N;
  exit_reason: string | null;
}

export interface Feed {
  overview: Overview;
  strategies: Strategy[];
  equity: EquityPoint[];
  open: OpenPosition[];
  trades: Trade[];
  tokens: Token[];
  movers: Mover[];
  timing: TimingRow[];
  base: BaseRow[];
  fails: FailRow[];
  backfill: Backfill;
  backtest: BacktestRow[];
  exec: ExecAccount | null;
  exec_trades: ExecTrade[];
  exec_live: LiveAccount | null;
  exec_live_trades: ExecTrade[];
}

// ---------- coercion ----------

type Raw = Record<string, unknown>;

/** Number() for feed values; null, "", booleans and non-numbers become null ("—" in the UI). */
export function num(v: unknown): number | null {
  if (v === null || v === undefined || v === "" || typeof v === "boolean") return null;
  const n = Number(v);
  return Number.isFinite(n) ? n : null;
}

const rec = (v: unknown): Raw =>
  v !== null && typeof v === "object" && !Array.isArray(v) ? (v as Raw) : {};
const list = (v: unknown): Raw[] => (Array.isArray(v) ? v.map(rec) : []);
const str = (v: unknown): string | null =>
  typeof v === "string" ? (v === "" ? null : v) : typeof v === "number" ? String(v) : null;
const text = (v: unknown, fallback = "?"): string => str(v) ?? fallback;
const bool = (v: unknown): boolean | null => (typeof v === "boolean" ? v : null);
const safety = (v: unknown): Safety => (v === "pass" || v === "fail" ? v : "pending");
/** ISO date string or Unix seconds -> Unix seconds. */
function isoToSec(v: unknown): number | null {
  if (typeof v === "string" && Number.isNaN(Number(v))) {
    const ms = Date.parse(v);
    return Number.isFinite(ms) ? Math.floor(ms / 1000) : null;
  }
  return num(v);
}

export function normalizeFeed(input: unknown): Feed {
  const d = rec(input);
  const o = rec(d["overview"]);
  const b = rec(d["backfill"]);
  return {
    overview: {
      generated: num(o["generated"]),
      started: num(o["started"]),
      sol_usd: num(o["sol_usd"]),
      graduations: num(o["graduations"]),
      tracking: num(o["tracking"]),
      dead: num(o["dead"]),
      safety_checked: num(o["safety_checked"]),
      safety_passed: num(o["safety_passed"]),
      honeypot_ok: num(o["honeypot_ok"]),
      pct_run50: num(o["pct_run50"]),
      pct_run100: num(o["pct_run100"]),
      pct_run300: num(o["pct_run300"]),
      last_tick: isoToSec(o["last_tick"]),
      ticks_10m: num(o["ticks_10m"]),
    },
    strategies: list(d["strategies"])
      .map((s, i) => ({
        id: text(s["id"], `strategy_${i}`),
        ord: num(s["ord"]) ?? i,
        name: text(s["name"], ""),
        desc: text(s["desc"], ""),
        trades: num(s["trades"]) ?? 0,
        open: num(s["open"]) ?? 0,
        coins: num(s["coins"]),
        win_rate: num(s["win_rate"]),
        total_pnl: num(s["total_pnl"]),
        total_pnl5: num(s["total_pnl5"]),
        avg_pnl: num(s["avg_pnl"]),
        worst: num(s["worst"]),
        best: num(s["best"]),
        profit_factor: num(s["profit_factor"]),
        first_half_avg: num(s["first_half_avg"]),
        second_half_avg: num(s["second_half_avg"]),
        ci90_low: num(s["ci90_low"]),
        ci90_high: num(s["ci90_high"]),
        equity: num(s["equity"]),
        equity5: num(s["equity5"]),
        active: bool(s["active"]) ?? true,
        focus: bool(s["focus"]) ?? bool(s["active"]) ?? true,
      }))
      .sort((a, b2) => a.ord - b2.ord),
    equity: list(d["equity"]).flatMap((e) => {
      const ts = num(e["ts"]);
      return ts === null
        ? []
        : [
            {
              strategy: text(e["strategy"]),
              ts,
              equity: num(e["equity"]),
              equity5: num(e["equity5"]),
            },
          ];
    }),
    open: list(d["open"]).map((p, i) => ({
      id: text(p["id"], `open_${i}`),
      strategy: text(p["strategy"]),
      symbol: text(p["symbol"]),
      mint: text(p["mint"], ""),
      leg: num(p["leg"]),
      status: text(p["status"], "open"),
      conf: num(p["conf"]),
      entry_ts: num(p["entry_ts"]),
      entry_px: num(p["entry_px"]),
      last_px: num(p["last_px"]),
      liq: num(p["liq"]),
      unreal_pct: num(p["unreal_pct"]),
    })),
    trades: list(d["trades"]).map((t, i) => ({
      id: text(t["id"], `trade_${i}`),
      strategy: text(t["strategy"]),
      symbol: text(t["symbol"]),
      mint: text(t["mint"], ""),
      leg: num(t["leg"]),
      conf: num(t["conf"]),
      entry_ts: num(t["entry_ts"]),
      exit_ts: num(t["exit_ts"]),
      pnl5: num(t["pnl5"]),
      pnl10: num(t["pnl10"]),
      pnl_pct: num(t["pnl_pct"]),
      peak_pct: num(t["peak_pct"]),
      trough_pct: num(t["trough_pct"]),
      exit_reason: str(t["exit_reason"]),
    })),
    tokens: list(d["tokens"]).map((t, i) => ({
      mint: text(t["mint"], `token_${i}`),
      symbol: text(t["symbol"]),
      grad_ts: num(t["grad_ts"]),
      change_pct: num(t["change_pct"]),
      best5_pct: num(t["best5_pct"]),
      last_liq: num(t["last_liq"]),
      status: str(t["status"]),
      safety: safety(t["safety"]),
      reasons: str(t["reasons"]),
      spark: Array.isArray(t["spark"])
        ? t["spark"].flatMap((p: unknown): Array<[number, number]> => {
            if (!Array.isArray(p)) return [];
            const ts = num(p[0]);
            const px = num(p[1]);
            return ts !== null && px !== null ? [[ts, px]] : [];
          })
        : [],
    })),
    movers: list(d["movers"]).map((m, i) => ({
      mint: text(m["mint"], `mover_${i}`),
      symbol: text(m["symbol"]),
      grad_ts: num(m["grad_ts"]),
      best5_pct: num(m["best5_pct"]),
      best5_min: num(m["best5_min"]),
      safety: safety(m["safety"]),
      honeypot_ok: bool(m["honeypot_ok"]),
      last_liq: num(m["last_liq"]),
      status: str(m["status"]),
    })),
    timing: list(d["timing"]).map((t) => ({
      window: text(t["window"], "—"),
      tokens: num(t["tokens"]),
      runs50: num(t["runs50"]),
      runs100: num(t["runs100"]),
      runs300: num(t["runs300"]),
    })),
    base: list(d["base"]).map((r) => ({
      minutes: num(r["minutes"]),
      tokens: num(r["tokens"]),
      median_pct: num(r["median_pct"]),
      died_pct: num(r["died_pct"]),
      halved_pct: num(r["halved_pct"]),
      doubled_pct: num(r["doubled_pct"]),
    })),
    fails: list(d["fails"]).map((f) => ({
      reason: text(f["reason"], "Unknown"),
      tokens: num(f["tokens"]) ?? 0,
    })),
    backfill: {
      tokens: num(b["tokens"]),
      oldest: num(b["oldest"]),
      newest: num(b["newest"]),
      with_pool: num(b["with_pool"]),
      candles_done: num(b["candles_done"]),
      candles_pending: num(b["candles_pending"]),
      candles: num(b["candles"]),
      discovery_done: Boolean(b["discovery_done"]),
    },
    backtest: list(d["backtest"]).map((r) => ({
      run: str(r["run"]),
      strategy: text(r["strategy"]),
      cfg:
        typeof r["cfg"] === "string"
          ? r["cfg"]
          : r["cfg"] === null || r["cfg"] === undefined
            ? "default"
            : JSON.stringify(r["cfg"]),
      half: text(r["half"], ""),
      trades: num(r["trades"]),
      coins: num(r["coins"]),
      win_pct: num(r["win_pct"]),
      avg10: num(r["avg10"]),
      total10: num(r["total10"]),
      total5: num(r["total5"]),
      ci_lo: num(r["ci_lo"]),
      ci_hi: num(r["ci_hi"]),
      worst: num(r["worst"]),
      median_ret_pct: num(r["median_ret_pct"]),
    })),
    exec: d["exec"] ? normalizeExec(rec(d["exec"])) : null,
    exec_trades: list(d["exec_trades"]).map(normalizeExecTrade),
    exec_live: d["exec_live"] ? normalizeLive(rec(d["exec_live"])) : null,
    exec_live_trades: list(d["exec_live_trades"]).map(normalizeExecTrade),
  };
}

function normalizeExecTrade(t: Raw): ExecTrade {
  return {
    id: num(t["id"]) ?? 0,
    symbol: text(t["symbol"], str(t["mint"])?.slice(0, 6) ?? "?"),
    mint: text(t["mint"], ""),
    status: text(t["status"], ""),
    buy_ts: num(t["buy_ts"]),
    sell_ts: num(t["sell_ts"]),
    size_usd: num(t["size_usd"]),
    pnl_usd: num(t["pnl_usd"]),
    paper_pnl_usd: num(t["paper_pnl_usd"]),
    buy_impact_pct: num(t["buy_impact_pct"]),
    sell_impact_pct: num(t["sell_impact_pct"]),
    exit_reason: str(t["exit_reason"]),
  };
}

function normalizeLive(e: Raw): LiveAccount {
  return {
    armed: bool(e["armed"]) ?? false,
    last_run: isoToSec(e["last_run"]),
    deposit_usd: num(e["deposit_usd"]),
    wallet_usd: num(e["wallet_usd"]),
    wallet_address: str(e["wallet_address"]),
    sol_usd: num(e["sol_usd"]),
    trades: num(e["trades"]),
    wins: num(e["wins"]),
    open: num(e["open"]),
    failed: num(e["failed"]),
    pnl_usd: num(e["pnl_usd"]),
  };
}

/** Profit above the deposit that can be sent out of the live wallet (never negative), in dollars and SOL. */
export function withdrawable(e: LiveAccount): { usd: number; sol: number | null } | null {
  if (e.wallet_usd === null || e.deposit_usd === null) return null;
  const usd = Math.max(0, e.wallet_usd - e.deposit_usd);
  return { usd, sol: e.sol_usd ? usd / e.sol_usd : null };
}

function normalizeExec(e: Raw): ExecAccount {
  return {
    strategy: str(e["strategy"]),
    mode: e["mode"] === "live" ? "live" : "dry",
    armed: bool(e["armed"]) ?? false,
    last_run: isoToSec(e["last_run"]),
    bankroll_usd: num(e["bankroll_usd"]),
    size_usd: num(e["size_usd"]),
    trades: num(e["trades"]),
    wins: num(e["wins"]),
    open: num(e["open"]),
    failed: num(e["failed"]),
    pnl_usd: num(e["pnl_usd"]),
    paper_pnl_same_trades: num(e["paper_pnl_same_trades"]),
    pnl_on_paired: num(e["pnl_on_paired"]),
    avg_buy_impact_pct: num(e["avg_buy_impact_pct"]),
    size_pct: num(e["size_pct"]),
    max_open: num(e["max_open"]),
  };
}

/** Cash now = bankroll + closed results; money in open positions is shown separately. */
export function execBalance(e: ExecAccount): number | null {
  if (e.bankroll_usd === null) return null;
  return e.bankroll_usd + (e.pnl_usd ?? 0);
}

export const feedQueryOptions = queryOptions({
  queryKey: ["solbot-feed"],
  queryFn: async ({ signal }): Promise<Feed> => {
    const res = await fetch(FEED_URL, { signal, cache: "no-store" });
    if (!res.ok) throw new Error(`Solbot feed responded with ${res.status}`);
    return normalizeFeed(await res.json());
  },
  refetchInterval: POLL_MS,
  placeholderData: keepPreviousData,
  retry: 1,
  staleTime: POLL_MS / 2,
});

// ---------- strategies ----------

const STRATEGY_META: Record<string, { name: string; color: string }> = {
  control_all: { name: "Control (buy everything)", color: "var(--strat-control)" },
  safe_hold: { name: "Safety-filtered", color: "var(--strat-safe)" },
  momentum_5m: { name: "5-min momentum", color: "var(--strat-momentum)" },
  dip_buy: { name: "Dip buy", color: "var(--strat-dip)" },
  dip_buy_raw: { name: "Dip buy (honeypot-only)", color: "var(--strat-dip-raw)" },
  scalper_98: { name: "98% trap", color: "var(--strat-scalper)" },
  pump_rider: { name: "Pump rider", color: "var(--strat-rider)" },
  pump_rider_raw: { name: "Pump rider (honeypot-only)", color: "var(--strat-rider-raw)" },
  momentum_5m_raw: { name: "5-min momentum (honeypot-only)", color: "var(--strat-momentum-raw)" },
  momentum_trail: { name: "Momentum + trailing exit", color: "var(--strat-momentum-trail)" },
  momentum_trail_raw: {
    name: "Momentum + trailing (honeypot-only)",
    color: "var(--strat-momentum-trail-raw)",
  },
  pump_rider_trail_raw: {
    name: "Pump rider + trailing (honeypot-only)",
    color: "var(--strat-rider-trail-raw)",
  },
  momentum_guard_raw: {
    name: "Momentum + rug guard (honeypot-only)",
    color: "var(--strat-momentum-guard-raw)",
  },
  pump_rider_trail_guard_raw: {
    name: "Pump rider + trailing + guard (honeypot-only)",
    color: "var(--strat-rider-guard-raw)",
  },
  // "Up 50%+ in 5 min" paper test on real Jupiter quotes (solbot-pump); one hue, darker = longer hold
  pump50_h5: { name: "Up 50% in 5 min · sell after 5 min", color: "var(--strat-pump50-h5)" },
  pump50_h10: { name: "Up 50% in 5 min · sell after 10 min", color: "var(--strat-pump50-h10)" },
  pump50_h15: { name: "Up 50% in 5 min · sell after 15 min", color: "var(--strat-pump50-h15)" },
};

export function strategyName(id: string, fallback?: string): string {
  return STRATEGY_META[id]?.name ?? (fallback && fallback !== "" ? fallback : id);
}
export function strategyColor(id: string): string {
  return STRATEGY_META[id]?.color ?? "var(--muted-foreground)";
}

export type VerdictTone = "good" | "bad" | "neutral" | "muted";
export interface Verdict {
  label: "Too few trades" | "Promising" | "Losing" | "No edge yet";
  tone: VerdictTone;
  why: string;
}
type VerdictInput = Pick<
  Strategy,
  "trades" | "ci90_low" | "ci90_high" | "first_half_avg" | "second_half_avg"
>;

export function verdict(s: VerdictInput): Verdict {
  if (s.trades < 30) {
    return { label: "Too few trades", tone: "muted", why: "Fewer than 30 closed trades." };
  }
  if (
    s.ci90_low !== null &&
    s.ci90_low > 0 &&
    s.first_half_avg !== null &&
    s.first_half_avg > 0 &&
    s.second_half_avg !== null &&
    s.second_half_avg > 0
  ) {
    return {
      label: "Promising",
      tone: "good",
      why: "The whole 90% range is above zero and both halves made money.",
    };
  }
  if (s.ci90_high !== null && s.ci90_high < 0) {
    return { label: "Losing", tone: "bad", why: "The whole 90% range is below zero." };
  }
  return { label: "No edge yet", tone: "neutral", why: "The 90% range still includes zero." };
}

// ---------- backtest ----------

export interface BacktestPick {
  strategy: string;
  train: BacktestRow | null;
  test: BacktestRow | null;
}
export const BACKTEST_MIN_TRADES = 30;

/** Per strategy: the config with the best TRAIN avg10 (min 30 trades) and its TEST-half row. */
export function pickBacktests(rows: BacktestRow[]): BacktestPick[] {
  const ids: string[] = [];
  for (const r of rows) if (!ids.includes(r.strategy)) ids.push(r.strategy);
  return ids.map((strategy) => {
    const mine = rows.filter((r) => r.strategy === strategy);
    let train: BacktestRow | null = null;
    for (const r of mine) {
      if (r.half !== "train" || r.avg10 === null || (r.trades ?? 0) < BACKTEST_MIN_TRADES) continue;
      if (train === null || r.avg10 > (train.avg10 ?? -Infinity)) train = r;
    }
    if (train === null) return { strategy, train: null, test: null };
    const best = train;
    const tests = mine.filter((r) => r.half === "test" && r.cfg === best.cfg);
    const test = tests.find((r) => r.run === best.run) ?? tests[0] ?? null;
    return { strategy, train: best, test };
  });
}

// ---------- equity chart ----------

export type EquityRow = Record<string, number>;

/** Each strategy's paper account starts with ten trades' worth: $50 at $5 a trade, $100 at $10. */
export function bankroll(size: TradeSize): number {
  return size * 10;
}

/** One row per timestamp with every strategy's account value carried forward; starts at the bankroll. */
export function buildEquityRows(
  points: EquityPoint[],
  strategyIds: string[],
  started: number | null,
  size: TradeSize,
): EquityRow[] {
  const usable = points
    .map((p) => ({ strategy: p.strategy, ts: p.ts, value: size === 5 ? p.equity5 : p.equity }))
    .filter((p): p is { strategy: string; ts: number; value: number } => p.value !== null)
    .sort((a, b) => a.ts - b.ts);
  const first = usable[0];
  if (!first) return [];
  const ids = [...strategyIds];
  for (const p of usable) if (!ids.includes(p.strategy)) ids.push(p.strategy);
  const startTs = started !== null && started < first.ts ? started : first.ts - 60;
  const last: EquityRow = {};
  for (const id of ids) last[id] = bankroll(size);
  const rows: EquityRow[] = [{ ts: startTs, ...last }];
  for (const p of usable) {
    last[p.strategy] = p.value;
    const prev = rows[rows.length - 1];
    if (prev && prev["ts"] === p.ts) prev[p.strategy] = p.value;
    else rows.push({ ts: p.ts, ...last });
  }
  return rows;
}

/**
 * The combined paper account: every strategy starts at the bankroll for the trade size, so the
 * account starts at bankroll x strategies and moves by the sum of their results. One point per row.
 */
export function buildAccountSeries(
  rows: EquityRow[],
  strategyIds: string[],
  size: TradeSize,
): { ts: number; value: number }[] {
  return rows.map((r) => {
    let value = 0;
    for (const id of strategyIds) value += r[id] ?? bankroll(size);
    return { ts: r["ts"] ?? 0, value };
  });
}

/** Keeps the points inside the last `seconds` (all of them for null), plus the one just before as a start. */
export function sliceRange<T extends { ts: number }>(
  points: T[],
  seconds: number | null,
  now: number,
): T[] {
  if (seconds === null || points.length === 0) return points;
  const from = now - seconds;
  const i = points.findIndex((p) => p.ts >= from);
  if (i === -1) return points.slice(-1);
  return points.slice(Math.max(0, i - 1));
}

/**
 * Focus view: keeps only the focus strategies and their equity points, trades and open
 * positions. With showAll, or when nothing is marked focus, the feed comes back unchanged.
 */
export function focusFeed(feed: Feed, showAll: boolean): Feed {
  if (showAll) return feed;
  const ids = new Set(feed.strategies.filter((s) => s.focus).map((s) => s.id));
  if (ids.size === 0) return feed;
  return {
    ...feed,
    strategies: feed.strategies.filter((s) => ids.has(s.id)),
    equity: feed.equity.filter((e) => ids.has(e.strategy)),
    open: feed.open.filter((o) => ids.has(o.strategy)),
    trades: feed.trades.filter((t) => ids.has(t.strategy)),
  };
}

// ---------- formatting ----------

const MINUS = "\u2212";
export const DASH = "—";

function fixed(v: number, digits: number): string {
  return Math.abs(v).toLocaleString("en-US", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
}
function sign(v: number, body: string): string {
  if (Number(body.replace(/,/g, "")) === 0) return "";
  return v > 0 ? "+" : MINUS;
}

/** +$1.23 / −$4.56 / $0.00 / — */
export function fmtMoney(v: number | null, digits = 2): string {
  if (v === null) return DASH;
  const body = fixed(v, digits);
  return `${sign(v, body)}$${body}`;
}
/** +12.3% / −4.5% / 0.0% / — */
export function fmtPct(v: number | null, digits = 1): string {
  if (v === null) return DASH;
  const body = fixed(v, digits);
  return `${sign(v, body)}${body}%`;
}
/** Unsigned share such as 27.5% */
export function fmtShare(v: number | null, digits = 1): string {
  return v === null ? DASH : `${fixed(v, digits)}%`;
}
export function fmtInt(v: number | null): string {
  return v === null ? DASH : Math.round(v).toLocaleString("en-US");
}
/** SOL amount for a send field: rounded down to 4 decimals (never more than you have), zeros trimmed. */
export function fmtSol(v: number | null): string {
  if (v === null || v < 0) return DASH;
  return (Math.floor(v * 1e4) / 1e4).toFixed(4).replace(/\.?0+$/, "");
}
/** Unsigned dollars: $15,070 or $72.58 */
export function fmtUsd(v: number | null, digits = 0): string {
  if (v === null) return DASH;
  return `${v < 0 ? MINUS : ""}$${fixed(v, digits)}`;
}
export function fmtAgo(ts: number | null, now: number): string {
  if (ts === null) return DASH;
  const d = Math.max(0, Math.floor(now - ts));
  if (d < 60) return `${d}s ago`;
  if (d < 3600) return `${Math.floor(d / 60)}m ago`;
  if (d < 86400) return `${Math.floor(d / 3600)}h ago`;
  return `${Math.floor(d / 86400)}d ago`;
}
/** Live holding time as mm:ss (minutes keep counting past 59). */
export function fmtHeld(seconds: number | null): string {
  if (seconds === null) return DASH;
  const s = Math.max(0, Math.floor(seconds));
  return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
}
const trim = (v: number) => String(Math.round(v * 10) / 10);
/** 5 -> "5 min", 60 -> "1 h", 1440 -> "1 day" */
export function fmtMinutes(minutes: number | null): string {
  if (minutes === null) return DASH;
  if (minutes < 60) return `${trim(minutes)} min`;
  if (minutes < 1440) return `${trim(minutes / 60)} h`;
  const days = minutes / 1440;
  return `${trim(days)} ${days === 1 ? "day" : "days"}`;
}
export function fmtDateTime(ts: number | null): string {
  if (ts === null) return DASH;
  return new Date(ts * 1000).toLocaleString("en-US", {
    month: "short",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  });
}
export function fmtClock(ts: number): string {
  return new Date(ts * 1000).toLocaleTimeString("en-US", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  });
}
export function toneClass(v: number | null): string {
  if (v === null || v === 0) return "text-muted-foreground";
  return v > 0 ? "text-gain" : "text-loss";
}
