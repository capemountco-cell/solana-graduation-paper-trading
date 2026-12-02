<!-- LOVABLE:BEGIN -->
> [!IMPORTANT]
> This project is connected to [Lovable](https://lovable.dev). Avoid rewriting
> published git history — force pushing, or rebasing/amending/squashing commits
> that are already pushed — as it rewrites history on Lovable's side and the
> user will likely lose their project history.
>
> Commits you push to the connected branch sync back to Lovable and show up in
> the editor, so keep the branch in a working state.

## What Lovable manages

Rules outside this block are the project's own. Change the pieces below in
Lovable, not by hand. With the [Lovable MCP](https://mcp.lovable.dev)
connected, `send_message` asks Lovable to do it; otherwise ask the user to
use the editor.

- **Database.** Do not add or edit `supabase/migrations/` or `drizzle/`.
  Ask Lovable to change the schema.
- **Generated files.** Do not edit a file whose header says it is automatically
  generated.
- **AI gateway.** Keep model calls on Lovable's gateway, and keep
  `LOVABLE_API_KEY` out of browser code.
- **Connectors.** Lovable provides native connectors. `list_connectors` shows
  which are enabled; `add_connector` only returns the dashboard link. When a
  connector is enabled, calls go through the connector gateway and need
  `LOVABLE_API_KEY`. When Lovable does not provide one, users can bring their
  own key and store it in Secrets.
- **Secrets.** Lovable manages them. Do not put secret values in the repo.
<!-- LOVABLE:END -->

## Project rules

- No backend: the page polls the public Solbot feed from the browser with React Query (`feedQueryOptions` in `src/lib/solbot.ts`); do not add server functions, loaders or Cloud. Why: the user wants a read-only, feed-only app.
- All feed parsing goes through `normalizeFeed` in `src/lib/solbot.ts`, which coerces string numerics to `number | null`; components never call `Number()` on feed values. Why: the feed sends Postgres numerics as strings and nulls render as "—".
- Format with the `fmt*` helpers in `src/lib/solbot.ts` (signed money/percent, commas, relative time). Why: one consistent number style.
- Strategy names and colors come from `strategyName` / `strategyColor` (tokens `--strat-*` in `src/styles.css`). Why: each strategy keeps one fixed color everywhere.
- Live clocks use `useNow()` (`src/lib/use-now.ts`) inside small leaf components only. Why: avoids re-rendering the whole dashboard every second.
- Trade size ($5/$10) lives in the `size` search param on `/` and reaches sections via `SizeContext`. Why: the toggle must switch every P&L figure at once.
- Feed rules (verdict, backtest pick, formatting) are tested in `src/test/solbot.test.ts`.
