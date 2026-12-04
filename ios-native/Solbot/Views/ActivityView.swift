import SwiftUI
import UIKit
import UserNotifications

/// Activity: real-money trades first, then practice trades, open positions, movers and bot health.
struct ActivityView: View {
    init() {}

    var body: some View {
        Screen(title: "Activity") { feed in
            AlertsCard()
            TradesCard(title: "Real money", subtitle: "Trades with your wallet", trades: feed.shownLiveTrades, real: true,
                       empty: feed.live?.isSetUp == true ? "No real trades yet. The bot buys on the next signal." : "Real trading isn't set up.")
            TradesCard(title: "Practice account", subtitle: "Fake money, real Jupiter prices", trades: feed.shownPaperTrades, real: false,
                       empty: "No practice trades yet.")
            OpenPositionsCard(feed: feed)
            MoversCard(movers: feed.movers)
            BotHealthCard(overview: feed.overview)
        }
    }
}

private struct TradesCard: View {
    var title: String
    var subtitle: String
    var trades: [ExecTrade]
    var real: Bool
    var empty: String

    var body: some View {
        let rows = Array(trades.prefix(30))
        Card(title: title, subtitle: subtitle) {
            if rows.isEmpty {
                Text(empty).font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, t in
                        ActivityRow(trade: t, real: real)
                        if i < rows.count - 1 { Divider().padding(.leading, 52) }
                    }
                }
            }
        }
    }
}

private struct OpenPositionsCard: View {
    var feed: Feed

    var body: some View {
        Card(title: "Open positions", subtitle: "Paper positions across all running strategies") {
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
                                    HStack(spacing: 6) {
                                        Text(p.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                                        RiskBadge(score: p.risk, flags: p.riskList)
                                    }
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
                StatTile(label: "Graduations", value: Fmt.int(overview.graduations))
                StatTile(label: "SOL", value: Fmt.usd(overview.solUsd))
            }
            Text("Last check \(Fmt.ago(overview.lastTick)).").font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Trade alert settings: real-money alerts on by default, practice-trade alerts off by default.
private struct AlertsCard: View {
    @AppStorage(Notifier.realKey) private var real = true
    @AppStorage(Notifier.practiceKey) private var practice = false
    @State private var allowed: Bool?

    var body: some View {
        Card(title: "Trade alerts", subtitle: "A notification when the bot buys or sells") {
            if allowed == false {
                HStack {
                    Text("Notifications are off for Solbot.").font(.subheadline)
                    Spacer()
                    Button("Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }.font(.subheadline.weight(.semibold))
                }
            }
            Toggle(isOn: $real) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Real money").font(.subheadline)
                    Text("Every buy, sell, stuck sale and pause").font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $practice) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Practice trades").font(.subheadline)
                    Text("Fake-money buys and sells").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text("Instant while the app is open. When it's closed, iOS checks in the background on its own schedule (usually every 15–60 minutes), so an alert can arrive late.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .task {
            let s = await UNUserNotificationCenter.current().notificationSettings()
            allowed = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
        }
    }
}
