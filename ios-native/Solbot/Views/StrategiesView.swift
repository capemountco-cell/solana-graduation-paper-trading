import SwiftUI
import UIKit

struct StrategiesView: View {
    @State private var showAll = false

    init() {}

    var body: some View {
        Screen(title: "Strategies") { feed in
            let running = feed.strategies.filter { $0.active }
            let shown = showAll ? feed.strategies : running
            Picker("Show", selection: $showAll) {
                Text("Running (\(running.count))").tag(false)
                Text("All (\(feed.strategies.count))").tag(true)
            }
            .pickerStyle(.segmented)
            RiskScoreCard(buckets: feed.risk, skipAt: feed.riskSkipAt)
            TimeLimitCard(rows: feed.holdTest, current: feed.holdCurrentMin, after: feed.after)
            ForEach(shown.sorted { ($0.totalPnl ?? -.infinity) > ($1.totalPnl ?? -.infinity) }) { s in
                StrategyCard(strategy: s, mirrored: s.id == feed.paper?.strategy)
            }
            Text("Live paper results per $10 trade since launch. The 90% range shows how sure we can be: a range entirely above $0 means a real edge; one that crosses $0 means not proven yet.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct StrategyCard: View {
    var strategy: Strategy
    var mirrored: Bool

    var body: some View {
        Card {
            HStack(alignment: .top) {
                Circle().fill(StrategyColor.of(strategy.id)).frame(width: 10, height: 10).padding(.top, 5)
                VStack(alignment: .leading, spacing: 2) {
                    Text(strategy.name).font(.headline)
                    if let d = strategy.desc { Text(d).font(.caption).foregroundStyle(.secondary).lineLimit(3) }
                }
                Spacer()
                if mirrored { Pill(text: "Test account", color: .gain) }
                else if !strategy.active { Pill(text: "Paused") }
            }
            HStack(spacing: 8) {
                StatTile(label: "Total", value: Fmt.money(strategy.totalPnl), tone: .tone(strategy.totalPnl))
                StatTile(label: "Trades", value: Fmt.int(strategy.trades))
                StatTile(label: "Win rate", value: Fmt.share(strategy.winRate))
            }
            HStack {
                Text("Avg \(Fmt.money(strategy.avgPnl)) a trade")
                Spacer()
                Text("90% range \(Fmt.money(strategy.ciLow)) to \(Fmt.money(strategy.ciHigh))")
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}
