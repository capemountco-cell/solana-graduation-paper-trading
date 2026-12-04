import { describe, expect, it } from "vitest";

import {
  buildAccountSeries,
  focusFeed,
  sliceRange,
  buildEquityRows,
  execBalance,
  fmtAgo,
  fmtHeld,
  fmtInt,
  fmtMinutes,
  fmtMoney,
  fmtPct,
  fmtSol,
  normalizeFeed,
  num,
  pickBacktests,
  verdict,
  withdrawable,
  type BacktestRow,
} from "@/lib/solbot";

const base = { trades: 40, ci90_low: 0.5, ci90_high: 2, first_half_avg: 1, second_half_avg: 1 };

describe("strategy verdict", () => {
  it("says Too few trades below 30 trades, whatever the numbers", () => {
    expect(verdict({ ...base, trades: 29 }).label).toBe("Too few trades");
  });
  it("says Promising when the 90% range is above zero and both halves are positive", () => {
    expect(verdict({ ...base, trades: 30 }).label).toBe("Promising");
  });
  it("does not say Promising when one half lost money", () => {
    expect(verdict({ ...base, second_half_avg: -0.1 }).label).toBe("No edge yet");
  });
  it("says Losing when the top of the 90% range is below zero", () => {
    expect(verdict({ ...base, ci90_low: -3, ci90_high: -0.5 }).label).toBe("Losing");
  });
  it("says No edge yet when the range straddles zero or is missing", () => {
    expect(verdict({ ...base, ci90_low: -1, ci90_high: 1 }).label).toBe("No edge yet");
    expect(verdict({ ...base, ci90_low: null, ci90_high: null }).label).toBe("No edge yet");
  });
});

describe("formatting", () => {
  it("formats money with a sign", () => {
    expect(fmtMoney(1.23)).toBe("+$1.23");
    expect(fmtMoney(-4.56)).toBe("−$4.56");
    expect(fmtMoney(-1234.5)).toBe("−$1,234.50");
    expect(fmtMoney(0)).toBe("$0.00");
    expect(fmtMoney(null)).toBe("—");
  });
  it("formats percentages with a sign", () => {
    expect(fmtPct(12.34)).toBe("+12.3%");
    expect(fmtPct(-100)).toBe("−100.0%");
    expect(fmtPct(null)).toBe("—");
  });
  it("formats counts, relative times, holding time and horizons", () => {
    expect(fmtInt(12345)).toBe("12,345");
    expect(fmtAgo(1000, 1000 + 185)).toBe("3m ago");
    expect(fmtAgo(1000, 1000 + 7300)).toBe("2h ago");
    expect(fmtHeld(125)).toBe("02:05");
    expect(fmtMinutes(5)).toBe("5 min");
    expect(fmtMinutes(60)).toBe("1 h");
    expect(fmtMinutes(1440)).toBe("1 day");
  });
});

describe("feed coercion", () => {
  it("turns numeric strings into numbers and null into null", () => {
    expect(num("-7.433")).toBe(-7.433);
    expect(num(null)).toBeNull();
    expect(num("")).toBeNull();
    const feed = normalizeFeed({
      overview: { sol_usd: "72.58", last_tick: "2026-12-02T20:11:48.943Z" },
      strategies: [{ id: "dip_buy", trades: "4", ci90_low: null, total_pnl: "-3.12" }],
    });
    expect(feed.overview.sol_usd).toBe(72.58);
    expect(feed.overview.last_tick).toBe(1796242308);
    expect(feed.strategies[0]?.trades).toBe(4);
    expect(feed.strategies[0]?.ci90_low).toBeNull();
    expect(feed.trades).toEqual([]);
  });
});

describe("equity rows", () => {
  it("starts every strategy at its bankroll and carries values forward", () => {
    const rows = buildEquityRows(
      [
        { strategy: "a", ts: 200, equity: 90, equity5: 95 },
        { strategy: "b", ts: 300, equity: 110, equity5: 105 },
      ],
      ["a", "b"],
      100,
      10,
    );
    expect(rows).toEqual([
      { ts: 100, a: 100, b: 100 },
      { ts: 200, a: 90, b: 100 },
      { ts: 300, a: 90, b: 110 },
    ]);
    expect(buildEquityRows([], ["a"], 100, 10)).toEqual([]);
    const five = buildEquityRows(
      [{ strategy: "a", ts: 200, equity: 90, equity5: 47 }],
      ["a"],
      100,
      5,
    );
    expect(five[0]).toEqual({ ts: 100, a: 50 });
  });
});

describe("backtest pick", () => {
  const row = (over: Partial<BacktestRow>): BacktestRow => ({
    run: "r1",
    strategy: "dip_buy",
    cfg: "A",
    half: "train",
    trades: 50,
    coins: 40,
    win_pct: 50,
    avg10: 0,
    total10: 0,
    total5: 0,
    ci_lo: null,
    ci_hi: null,
    worst: null,
    median_ret_pct: null,
    ...over,
  });
  it("picks the best train avg among configs with at least 30 trades, then its test half", () => {
    const picks = pickBacktests([
      row({ cfg: "A", avg10: 0.4 }),
      row({ cfg: "B", avg10: 0.9 }),
      row({ cfg: "C", avg10: 5, trades: 29 }),
      row({ cfg: "A", half: "test", avg10: 0.1 }),
      row({ cfg: "B", half: "test", avg10: -0.2 }),
    ]);
    expect(picks).toHaveLength(1);
    expect(picks[0]?.train?.cfg).toBe("B");
    expect(picks[0]?.test?.avg10).toBe(-0.2);
  });
  it("picks nothing when no train config has 30 trades", () => {
    expect(pickBacktests([row({ trades: 12 })])[0]?.train).toBeNull();
  });
});

describe("buildAccountSeries", () => {
  it("sums every strategy's account, treating missing ones as their $100 start at $10 a trade", () => {
    const rows = [
      { ts: 1, a: 100, b: 100 },
      { ts: 2, a: 90, b: 100 },
      { ts: 3, a: 90 },
    ];
    expect(buildAccountSeries(rows, ["a", "b"], 10)).toEqual([
      { ts: 1, value: 200 },
      { ts: 2, value: 190 },
      { ts: 3, value: 190 },
    ]);
  });
});

describe("sliceRange", () => {
  const pts = [10, 20, 30, 40].map((ts) => ({ ts }));
  it("returns everything for the All range", () => {
    expect(sliceRange(pts, null, 40)).toEqual(pts);
  });
  it("keeps the window plus one earlier point as the line's start", () => {
    expect(sliceRange(pts, 15, 40).map((p) => p.ts)).toEqual([20, 30, 40]);
  });
  it("keeps the last point when nothing falls inside the window", () => {
    expect(sliceRange(pts, 5, 100).map((p) => p.ts)).toEqual([40]);
  });
});

describe("live account / cash out", () => {
  it("parses the live block and computes profit above the deposit in dollars and SOL", () => {
    const f = normalizeFeed({
      exec_live: {
        armed: true,
        deposit_usd: "10",
        wallet_usd: "13.5",
        wallet_address: "AbC123",
        sol_usd: "70",
      },
    });
    const out = f.exec_live && withdrawable(f.exec_live);
    expect(out?.usd).toBeCloseTo(3.5);
    expect(out?.sol).toBeCloseTo(0.05);
    expect(f.exec_live?.wallet_address).toBe("AbC123");
    expect(normalizeFeed({}).exec_live).toBeNull();
  });
  it("never offers to withdraw more than the profit", () => {
    const f = normalizeFeed({ exec_live: { deposit_usd: 10, wallet_usd: 8, sol_usd: 70 } });
    expect(f.exec_live && withdrawable(f.exec_live)?.usd).toBe(0);
  });
  it("rounds SOL amounts down to 4 decimals and trims zeros", () => {
    expect(fmtSol(0.123456)).toBe("0.1234");
    expect(fmtSol(0.5)).toBe("0.5");
    expect(fmtSol(2)).toBe("2");
    expect(fmtSol(null)).toBe("—");
  });
});

describe("test account", () => {
  it("parses the exec block and computes the balance from bankroll plus closed results", () => {
    const f = normalizeFeed({
      exec: { mode: "dry", bankroll_usd: "50", pnl_usd: "-1.25", trades: 2, wins: 1 },
      exec_trades: [{ id: 1, mint: "abcdefgh", pnl_usd: "0.40" }],
    });
    expect(f.exec?.mode).toBe("dry");
    expect(f.exec && execBalance(f.exec)).toBeCloseTo(48.75);
    expect(f.exec_trades[0]?.symbol).toBe("abcdef");
    expect(normalizeFeed({}).exec).toBeNull();
  });
});

describe("focusFeed", () => {
  const feed = normalizeFeed({
    strategies: [
      { id: "a", ord: 1, active: true, focus: true },
      { id: "b", ord: 2, active: true, focus: false },
    ],
    equity: [
      { strategy: "a", ts: 1, equity: 101 },
      { strategy: "b", ts: 2, equity: 99 },
    ],
    open: [{ id: 1, strategy: "b" }],
    trades: [
      { id: 2, strategy: "a" },
      { id: 3, strategy: "b" },
    ],
  });
  it("keeps only focus strategies and their equity, trades and positions", () => {
    const f = focusFeed(feed, false);
    expect(f.strategies.map((s) => s.id)).toEqual(["a"]);
    expect(f.equity.map((e) => e.strategy)).toEqual(["a"]);
    expect(f.open).toEqual([]);
    expect(f.trades.map((t) => t.strategy)).toEqual(["a"]);
  });
  it("returns everything when showing all", () => {
    expect(focusFeed(feed, true)).toBe(feed);
  });
  it("treats a strategy without the flag as active", () => {
    expect(normalizeFeed({ strategies: [{ id: "x" }] }).strategies[0]?.active).toBe(true);
  });
  it("falls back to the active flag when the feed has no focus flag", () => {
    const s = normalizeFeed({ strategies: [{ id: "x", active: false }] }).strategies[0];
    expect(s?.focus).toBe(false);
  });
});
