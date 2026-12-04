import { Withdraw } from "@/components/solbot/withdraw";
import { TestAccount } from "@/components/solbot/test-account";
import { useQuery } from "@tanstack/react-query";
import { createFileRoute } from "@tanstack/react-router";
import { MotionConfig } from "framer-motion";
import { ChartLine, ListOrdered, Radio, TrendingUp, Wallet } from "lucide-react";

import { Backtest, HowItWorks } from "@/components/solbot/backtest";
import { EquityChart } from "@/components/solbot/equity-chart";
import { OpenPositions, TradeFeed } from "@/components/solbot/live";
import { SizeContext } from "@/components/solbot/primitives";
import { BaseRates, FailReasons, Graduations, Movers, Timing } from "@/components/solbot/research";
import { Scorecard } from "@/components/solbot/scorecard";
import { Hero, StrategyList } from "@/components/solbot/hero";
import { FeedDown, Header, KpiRow, LoadingState } from "@/components/solbot/top";
import { TooltipProvider } from "@/components/ui/tooltip";
import { feedQueryOptions, focusFeed, type TradeSize } from "@/lib/solbot";

const DESCRIPTION =
  "Live dashboard for a paper-trading research bot that simulates trading new Solana memecoins right after they graduate from Pump.fun. No real money.";

export const Route = createFileRoute("/")({
  // ?size=5 switches every P&L figure to $5 per trade; $10 is the default.
  // ?all=1 shows every strategy; by default the page focuses on the focus set (the momentum family).
  validateSearch: (search: Record<string, unknown>): { size?: 5; all?: 1 } => ({
    ...(search["size"] === 5 || search["size"] === "5" ? { size: 5 as const } : {}),
    ...(search["all"] === 1 || search["all"] === "1" ? { all: 1 as const } : {}),
  }),
  head: () => ({
    meta: [
      { title: "Solbot Live — paper-trading dashboard for Pump.fun graduations" },
      { name: "description", content: DESCRIPTION },
      { property: "og:title", content: "Solbot Live — paper-trading dashboard" },
      { property: "og:description", content: DESCRIPTION },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Index,
});

function Index() {
  const search = Route.useSearch();
  const navigate = Route.useNavigate();
  const size: TradeSize = search.size === 5 ? 5 : 10;
  const showAll = search.all === 1;
  const go = (next: { size?: 5; all?: 1 }) => {
    void navigate({ to: ".", search: next, replace: true, resetScroll: false });
  };
  const setSize = (next: TradeSize) =>
    go({ ...(next === 5 ? { size: 5 } : {}), ...(showAll ? { all: 1 } : {}) });
  const setShowAll = (next: boolean) =>
    go({ ...(size === 5 ? { size: 5 } : {}), ...(next ? { all: 1 } : {}) });

  // The feed is polled in the browser only; the page has no backend of its own.
  const { data: rawFeed, isError, dataUpdatedAt } = useQuery(feedQueryOptions);
  // Strategy sections follow the Focus / All filter; token research always shows everything.
  const feed = rawFeed ? focusFeed(rawFeed, showAll) : undefined;
  const counts = rawFeed
    ? {
        active: rawFeed.strategies.filter((s) => s.focus).length,
        all: rawFeed.strategies.length,
      }
    : { active: 0, all: 0 };

  return (
    <MotionConfig reducedMotion="user">
      <TooltipProvider delayDuration={150}>
        <SizeContext.Provider value={size}>
          <div className="min-h-screen bg-background text-foreground">
            <Header
              solUsd={feed?.overview.sol_usd ?? null}
              updatedAt={dataUpdatedAt}
              isError={isError}
            />
            <main className="mx-auto max-w-[1200px] space-y-6 px-4 pt-2 pb-28 sm:space-y-8 sm:px-6 md:pb-10">
              {isError && feed ? (
                <p
                  role="status"
                  className="rounded-2xl bg-loss/8 px-4 py-3 text-sm text-muted-foreground"
                >
                  <span className="font-semibold text-loss">Couldn't refresh the feed.</span>{" "}
                  Showing the last data received; retrying every 10 seconds.
                </p>
              ) : null}

              {!feed ? (
                isError ? (
                  <FeedDown />
                ) : (
                  <LoadingState />
                )
              ) : (
                <>
                  <div
                    id="home"
                    className="grid scroll-mt-20 gap-6 lg:grid-cols-[minmax(0,1.35fr)_minmax(0,1fr)] lg:gap-10"
                  >
                    <Hero feed={feed} size={size} onSize={setSize} />
                    <StrategyList
                      feed={feed}
                      size={size}
                      showAll={showAll}
                      onShowAll={setShowAll}
                      counts={counts}
                    />
                  </div>
                  <section aria-label="Right now">
                    <h2 className="mb-3 text-xl font-bold tracking-tight">Right now</h2>
                    <KpiRow feed={feed} size={size} />
                  </section>
                  <TestAccount exec={feed.exec} trades={feed.exec_trades} />
                  <div id="withdraw" className="scroll-mt-20">
                    <Withdraw live={feed.exec_live} />
                  </div>
                  <div
                    id="live"
                    className="grid scroll-mt-20 gap-4 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]"
                  >
                    <OpenPositions positions={feed.open} />
                    <TradeFeed trades={feed.trades} />
                  </div>
                  <div id="scorecard" className="scroll-mt-20 space-y-4">
                    <Scorecard strategies={feed.strategies} />
                    <EquityChart
                      points={feed.equity}
                      strategies={feed.strategies}
                      started={feed.overview.started}
                    />
                  </div>
                  <div id="research" className="scroll-mt-20 space-y-4">
                    <Graduations tokens={feed.tokens} />
                    <div className="grid gap-4 lg:grid-cols-2">
                      <Movers movers={feed.movers} />
                      <Timing timing={feed.timing} />
                    </div>
                    <div className="grid gap-4 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
                      <BaseRates base={feed.base} />
                      <FailReasons fails={feed.fails} />
                    </div>
                  </div>
                  <div id="backtest" className="scroll-mt-20">
                    <Backtest backfill={feed.backfill} rows={feed.backtest} />
                  </div>
                </>
              )}
              <HowItWorks />
            </main>
            <TabBar />
          </div>
        </SizeContext.Provider>
      </TooltipProvider>
    </MotionConfig>
  );
}

const TABS = [
  { href: "#home", label: "Home", icon: TrendingUp },
  { href: "#live", label: "Live", icon: Radio },
  { href: "#scorecard", label: "Scores", icon: ListOrdered },
  { href: "#backtest", label: "Backtest", icon: ChartLine },
  { href: "#withdraw", label: "Cash out", icon: Wallet },
] as const;

/** Phone-only bottom bar that jumps between the page's sections. */
function TabBar() {
  return (
    <nav
      aria-label="Sections"
      className="fixed inset-x-0 bottom-0 z-30 border-t bg-background/95 pb-[env(safe-area-inset-bottom)] backdrop-blur-md md:hidden"
    >
      <ul className="grid grid-cols-5">
        {TABS.map(({ href, label, icon: Icon }) => (
          <li key={href}>
            <a
              href={href}
              className="flex min-h-14 flex-col items-center justify-center gap-0.5 text-[11px] font-semibold text-muted-foreground hover:text-foreground focus-visible:text-foreground"
            >
              <Icon className="size-5" aria-hidden="true" />
              {label}
            </a>
          </li>
        ))}
      </ul>
    </nav>
  );
}
