import SwiftUI
import UIKit

struct LiveView: View {
    var body: some View {
        Screen(title: "Live") { feed in
            OpenPositionsCard(feed: feed)
            ClosedTradesCard(feed: feed)
            MoversCard(movers: feed.movers)
            BotHealthCard(overview: feed.overview)
        }
    }
}

private struct OpenPositionsCard: View {
    var feed: Feed

    var body: some View {
        Card(title: "Open positions", subtitle: "Paper trades being held right now") {
            if feed.open.isEmpty {
                Text("Nothing open. The bot buys when a coin is up 20%+ in its first 5–10 minutes.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    VStack(spacing: 0) {
                        ForEach(feed.open) { p in
                            HStack {
                                Circle().fill(StrategyColor.of(p.strategy)).frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text(feed.strategyName(p.strategy)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Fmt.pct(p.unrealPct)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                        .foregroundStyle(Color.tone(p.unrealPct))
                                    Text("held \(Fmt.held(p.entryTs, now: ctx.date))").font(.caption).monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                            if p.id != feed.open.last?.id { Divider() }
                        }
                    }
                }
            }
        }
    }
}

private struct ClosedTradesCard: View {
    var feed: Feed

    var body: some View {
        let rows = Array(feed.trades.prefix(20))
        Card(title: "Closed paper trades", subtitle: "Per $10 trade, all running strategies") {
            if rows.isEmpty {
                Text("No closed trades yet.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(rows) { t in
                        HStack(alignment: .firstTextBaseline) {
                            Circle().fill(StrategyColor.of(t.strategy)).frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text("\(t.exitReason ?? "closed") · \(Fmt.ago(t.exitTs))")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Text(Fmt.money(t.pnl10)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(Color.tone(t.pnl10))
                        }
                        .padding(.vertical, 8)
                        if t.id != rows.last?.id { Divider() }
                    }
                }
            }
        }
    }
}

private struct MoversCard: View {
    var movers: [Mover]

    var body: some View {
        let rows = Array(movers.prefix(10))
        Card(title: "Top movers", subtitle: "Biggest 5-minute runs after graduation (found after the fact)") {
            if rows.isEmpty {
                Text("No movers yet.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(rows) { m in
                        HStack {
                            Text(m.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Spacer()
                            Text(Fmt.pct(m.best5Pct, digits: 0)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(Color.gain)
                            Text(m.best5Min.map { "at \(Fmt.int($0))m" } ?? "")
                                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                                .frame(width: 52, alignment: .trailing)
                        }
                        .padding(.vertical, 6)
                        if m.id != rows.last?.id { Divider() }
                    }
                }
            }
        }
    }
}

private struct BotHealthCard: View {
    var overview: Overview

    var body: some View {
        Card(title: "Bot health") {
            HStack(spacing: 8) {
                StatTile(label: "Checks / 10 min", value: Fmt.int(overview.ticks10m),
                         tone: (overview.ticks10m ?? 0) >= 5 ? .gain : .loss)
                StatTile(label: "Graduations seen", value: Fmt.int(overview.graduations))
                StatTile(label: "SOL", value: Fmt.usd(overview.solUsd))
            }
            Text("Last check \(Fmt.ago(overview.lastTick)).").font(.caption).foregroundStyle(.secondary)
        }
    }
}
