import ActivityKit
import SwiftUI
import UIKit
import UserNotifications

/// Activity (Ember layout): "Trades today", a search field, Real / Paper / Open chips with the running total,
/// then one list card of trades. Paper positions, movers, alerts and bot health sit below.
struct ActivityView: View {
    @Binding var focusSearch: Bool
    @State private var query = ""
    @State private var filter: Filter = .real
    @State private var detail: ExecTrade?
    @EnvironmentObject private var store: FeedStore
    @FocusState private var searching: Bool

    enum Filter { case real, paper, open }

    init(focusSearch: Binding<Bool> = .constant(false)) { self._focusSearch = focusSearch }

    var body: some View {
        Screen {
            EmberHeader(icon: "list.bullet", crumb: "Activity", title: "Trades", grey: "today")
        } content: { feed in
            let list = rows(feed)
            let total = list.filter { !$0.0.isOpen }.compactMap { $0.0.pnl }.reduce(0, +)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 15)).foregroundStyle(Theme.muted)
                TextField("", text: $query, prompt: Text("Search coins").foregroundColor(Theme.muted))
                    .focused($searching)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .foregroundStyle(Theme.text)
                    .accessibilityLabel("Search coins")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted) }
                        .buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 14).frame(height: 46)
            .emberSurface(radius: 14)
            HStack(spacing: 8) {
                Chip(text: "Real", on: filter == .real) { filter = .real }
                Chip(text: "Paper", on: filter == .paper) { filter = .paper }
                Chip(text: "Open", on: filter == .open) { filter = .open }
                Spacer()
                if filter != .open {
                    Mono(Fmt.money(total), color: Color.tone(total), size: 12)
                }
            }
            if filter == .real && query.isEmpty, feed.scoreboard != nil {
                TodaySummaryCard(sb: feed.scoreboard)
            }
            TradeList(rows: Array(list.prefix(60)), empty: emptyText(feed), onTap: { detail = $0 })
            OpenPositionsCard(feed: feed)
            MoversCard(movers: feed.movers)
            AlertsCard()
            LiveActivityCard()
            BotHealthCard(overview: feed.overview)
        }
        .sheet(item: $detail) { t in TradeDetailSheet(trade: t, feed: store.feed ?? .placeholder) }
        .onChange(of: focusSearch) { _, on in
            if on { searching = true; focusSearch = false }
        }
    }

    private func rows(_ feed: Feed) -> [(ExecTrade, Bool)] {
        let all: [(ExecTrade, Bool)]
        switch filter {
        case .real: all = feed.shownLiveTrades.map { ($0, true) }
        case .paper: all = feed.shownPaperTrades.map { ($0, false) }
        case .open: all = (feed.shownLiveTrades.map { ($0, true) } + feed.shownPaperTrades.map { ($0, false) }).filter { $0.0.isOpen }
        }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return all
            .filter { q.isEmpty || $0.0.symbol.lowercased().contains(q) }
            .sorted { ($0.0.buyTs ?? .distantPast) > ($1.0.buyTs ?? .distantPast) }
    }

    private func emptyText(_ feed: Feed) -> String {
        if !query.isEmpty { return "No coins match \"\(query)\"." }
        switch filter {
        case .real: return feed.live?.isSetUp == true ? "No real trades yet. The bot buys on the next signal." : "Real trading isn't set up."
        case .paper: return "No paper trades yet."
        case .open: return "Nothing open right now."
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
                            if p.id != feed.open.last?.id { Rectangle().fill(Theme.line).frame(height: 1) }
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
                        if m.id != rows.last?.id { Rectangle().fill(Theme.line).frame(height: 1) }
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
                    Text("Paper trades").font(.subheadline)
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

/// Live Activity setting: worth, today's real P&L, open trades and loss-stop room on the Lock Screen and Dynamic Island.
private struct LiveActivityCard: View {
    @EnvironmentObject private var store: FeedStore
    @AppStorage(LiveActivityController.enabledKey) private var on = true
    @State private var allowed = true

    var body: some View {
        Card(title: "Live Activity", subtitle: "Balance & today's P&L on the Lock Screen") {
            if !allowed {
                HStack {
                    Text("Live Activities are off for Solbot.").font(.subheadline)
                    Spacer()
                    Button("Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }.font(.subheadline.weight(.semibold))
                }
            }
            Toggle(isOn: $on) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Activity on Lock Screen").font(.subheadline)
                    Text("Worth, today's P&L, open trades, loss stop room").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text("Updates live while the app is open, and on iOS's background refresh when it's closed. iOS ends it after 8 hours; it starts again the next time you open Solbot.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: on) { _, value in LiveActivityController.shared.setEnabled(value, feed: store.feed) }
        .task { allowed = LiveActivityController.systemAllows }
    }
}
