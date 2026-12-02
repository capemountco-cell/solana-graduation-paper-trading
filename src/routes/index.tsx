import { useQuery } from "@tanstack/react-query";
import { createFileRoute } from "@tanstack/react-router";
import { MotionConfig } from "framer-motion";

import { Backtest, HowItWorks } from "@/components/solbot/backtest";
import { EquityChart } from "@/components/solbot/equity-chart";
import { OpenPositions, TradeFeed } from "@/components/solbot/live";
import { SizeContext } from "@/components/solbot/primitives";
import {
  BaseRates,
  FailReasons,
  Graduations,
  Movers,
  Timing,
} from "@/components/solbot/research";
import { Scorecard } from "@/components/solbot/scorecard";
import { FeedDown, Header, KpiRow, LoadingState } from "@/components/solbot/top";
import { TooltipProvider } from "@/components/ui/tooltip";
import { feedQueryOptions, type TradeSize } from "@/lib/solbot";

const DESCRIPTION =
  "Live dashboard for a paper-trading research bot that simulates trading new Solana memecoins right after they graduate from Pump.fun. No real money.";

export const Route = createFileRoute("/")({
  // ?size=5 switches every P&L figure to $5 per trade; $10 is the default.
  validateSearch: (search: Record<string, unknown>): { size?: 5 } =>
    search["size"] === 5 || search["size"] === "5" ? { size: 5 } : {},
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
  const setSize = (next: TradeSize) => {
    void navigate({ to: ".", search: next === 5 ? { size: 5 } : {}, replace: true, resetScroll: false });
  };

  // The feed is polled in the browser only; the page has no backend of its own.
  const { data: feed, isError, dataUpdatedAt } = useQuery(feedQueryOptions);

  return (
    <MotionConfig reducedMotion="user">
      <TooltipProvider delayDuration={150}>
        <SizeContext.Provider value={size}>
          <div className="min-h-screen bg-background text-foreground">
            <Header
              solUsd={feed?.overview.sol_usd ?? null}
              updatedAt={dataUpdatedAt}
              isError={isError}
              size={size}
              onSize={setSize}
            />
            <main className="mx-auto max-w-[1500px] space-y-3 px-3 py-3 sm:space-y-4 sm:px-6 sm:py-4">
              {isError && feed ? (
                <p
                  role="status"
                  className="rounded-md border border-loss/30 bg-loss/5 px-3 py-2 text-xs text-muted-foreground"
                >
                  <span className="font-medium text-loss">Couldn't refresh the feed.</span> Showing
                  the last data received; retrying every 10 seconds.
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
                  <KpiRow feed={feed} size={size} />
                  <div className="grid gap-3 sm:gap-4 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
                    <OpenPositions positions={feed.open} />
                    <TradeFeed trades={feed.trades} />
                  </div>
                  <Scorecard strategies={feed.strategies} />
                  <EquityChart
                    points={feed.equity}
                    strategies={feed.strategies}
                    started={feed.overview.started}
                  />
                  <Graduations tokens={feed.tokens} />
                  <div className="grid gap-3 sm:gap-4 lg:grid-cols-2">
                    <Movers movers={feed.movers} />
                    <Timing timing={feed.timing} />
                  </div>
                  <div className="grid gap-3 sm:gap-4 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
                    <BaseRates base={feed.base} />
                    <FailReasons fails={feed.fails} />
                  </div>
                  <Backtest backfill={feed.backfill} rows={feed.backtest} />
                </>
              )}
              <HowItWorks />
            </main>
          </div>
        </SizeContext.Provider>
      </TooltipProvider>
    </MotionConfig>
  );
}
