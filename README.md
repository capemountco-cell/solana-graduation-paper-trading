# Solana Graduation Paper Trading

Build "Solbot Live": a single-page, real-time dashboard for a PAPER-TRADING research bot that simulates trading new Solana memecoins right after they graduate from Pump.fun. No real money, no wallet, no login, no database, no backend: the app ONLY reads one public read-only JSON feed and renders it. Do not enable Lovable Cloud/Supabase for this project.

DATA SOURCE
GET https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-api  (CORS open, no auth). Poll every 10 seconds with @tanstack/react-query (refetchInterval 10000, keep previous data). Show a small pulsing "LIVE" dot plus "updated Xs ago" (ticking every second), and a quiet error banner if a fetch fails (keep showing last data).
IMPORTANT: many numeric fields arrive as strings (Postgres bigint/numeric). Coerce with Number() everywhere before math/formatting. Timestamps (generated, started, grad_ts, entry_ts, exit_ts, ts, oldest, newest) are Unix SECONDS. Treat null as "—".

Feed shape (top-level keys):
- overview: {generated, started, sol_usd, graduations, tracking, dead, safety_checked, safety_passed, honeypot_ok, pct_run50, pct_run100, pct_run300, last_tick, ticks_10m}
- strategies[]: {id, ord, name, desc, trades, open, coins, win_rate, total_pnl, total_pnl5, avg_pnl, worst, best, profit_factor, first_half_avg, second_half_avg, ci90_low, ci90_high, equity, equity5}  (total_pnl = $ result at $10/trade, total_pnl5 = at $5/trade; equity starts at 100)
- equity[]: {strategy, ts, equity, equity5}  (account value after each closed trade; prepend a 100 starting point per strategy)
- open[]: {id, strategy, symbol, mint, leg, status ('pending_entry'|'open'|'pending_exit'), conf, entry_ts, entry_px, last_px, liq, unreal_pct}
- trades[]: closed trades, newest first: {id, strategy, symbol, mint, leg, conf, entry_ts, exit_ts, pnl5, pnl10, pnl_pct, peak_pct, trough_pct, exit_reason}
- tokens[]: latest graduations: {mint, symbol, grad_ts, change_pct, best5_pct, last_liq, status, safety ('pass'|'fail'|'pending'), reasons, spark: [[ts, price], ...]}
- movers[]: biggest 5-minute run-ups: {mint, symbol, grad_ts, best5_pct, best5_min, safety, honeypot_ok, last_liq, status}
- timing[]: {window, tokens, runs50, runs100, runs300}
- base[]: {minutes, tokens, median_pct, died_pct, halved_pct, doubled_pct}
- fails[]: {reason, tokens}
- backfill: {tokens, oldest, newest, with_pool, candles_done, candles_pending, candles, discovery_done}
- backtest[]: {run, strategy, cfg, half ('train'|'test'), trades, coins, win_pct, avg10, total10, total5, ci_lo, ci_hi, worst, median_ret_pct}  (may be empty)
- ticks[]: recent bot heartbeats {at, ms, snaps, entries, exits, rpc}

Strategy display names by id: control_all "Control (buy everything)", safe_hold "Safety-filtered", momentum_5m "5-min momentum", dip_buy "Dip buy", dip_buy_raw "Dip buy (honeypot-only)", scalper_98 "98% trap", pump_rider "Pump rider", pump_rider_raw "Pump rider (honeypot-only)". Give each a fixed distinct color used everywhere.

LAYOUT (dark trading-terminal look: near-black background, monospace numbers with tabular-nums, green for gains, red for losses, amber accent; dense but readable; fully responsive, works great on an iPhone at 390px wide with no horizontal page scroll — wide tables scroll inside their own container):
1. Header: "Solbot Live" + LIVE indicator + "Paper trading only · no real money" badge + SOL price.
2. Global $5 / $10 per-trade toggle (segmented control) that switches every P&L number and the equity chart between pnl5/equity5 and pnl10/equity.
3. KPI row: Graduations seen, Passed full safety (count and %), Paper trades closed / open, Total paper P&L (selected size), % of tokens with a +50% 5-min run, Bot health (ticks in last 10 min out of 10, green if >= 8).
4. "Open positions" live table/cards: token, strategy chip, leg, confidence, time held (live mm:ss), unrealized % (colored), pool liquidity. Flash a row briefly when it is new.
5. "Trade feed": newest closed trades as a scrolling ticker list: token, strategy chip, P&L % and $ (selected size), exit reason, time ago. Animate new items sliding in.
6. Strategy scorecard table: name, trades (+open), coins, win %, avg/trade, total (selected size), worst, 1st half vs 2nd half avg, 90% range (ci90_low to ci90_high), and a verdict pill: "Too few trades" if trades < 30; "Promising" if ci90_low > 0 and both halves > 0; "Losing" if ci90_high < 0; otherwise "No edge yet". Tooltip shows desc.
7. Equity chart (recharts LineChart, step lines, one line per strategy, dashed reference line at 100, legend toggles lines on/off).
8. "New graduations" grid of cards: symbol, time since graduation, sparkline of spark prices (log scale; green if change_pct >= 0 else red), change %, best 5-min run, liquidity, safety pill with reasons in a tooltip.
9. Two side-by-side panels: "Biggest 5-minute runs" (movers) and "When big runs happen" (timing table with bars).
10. "What happens after graduation" base-rate table (minutes -> label like "5 min", "1 h", "1 day"), with small inline bars for died/halved/doubled.
11. "Why tokens fail safety" horizontal bar list (fails).
12. "Historical backtest" section: show backfill progress (candles_done / tokens, progress bar, date range oldest→newest). If backtest has rows: for each strategy show the config with the best TRAIN avg10 (min 30 trades) and its TEST-half results side by side; label clearly that only test-half numbers count. If empty, say "Backtest runs once the 7-day backfill finishes."
13. Footer: short "How it works" notes: fills on next price update; 1% fee + 0.5% slippage + price impact + network fee per side; nothing here is financial advice.

Quality: handle empty arrays gracefully with designed empty states, format money like +$1.23 / −$4.56, percentages with sign, large numbers with commas, relative times ("3m ago"). Use shadcn/ui + Tailwind + recharts + framer-motion for subtle animations.

This project was built with [Lovable](https://lovable.dev).

**Live app**: https://solana-graduation-paper-trading.lovable.app

## Build with Lovable

Continue developing this project in the [Lovable editor](https://lovable.dev/projects/3e864ae3-6063-49c9-8eaf-1fda0081794a).

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: every change made in Lovable is committed straight to this repository.
- **Full ownership**: this code is yours. Push to `main` on GitHub and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```
