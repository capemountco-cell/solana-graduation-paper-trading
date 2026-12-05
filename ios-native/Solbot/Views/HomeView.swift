import Charts
import SwiftUI
import UIKit

/// Home: real money first (deep-green banking card), practice money below, then recent activity.
struct HomeView: View {
    @Binding var tab: AppTab
    var onLab: () -> Void = {}
    @EnvironmentObject private var store: FeedStore
    @State private var showAddFunds = false

    init(tab: Binding<AppTab>, onLab: @escaping () -> Void = {}) { self._tab = tab; self.onLab = onLab }

    var body: some View {
        let feed = store.feed ?? .placeholder
        let loading = store.feed == nil
        // header colour: green while in profit (cash-out vs money put in), near-black otherwise; fades between them
        let up = Self.inProfit(feed)
        let header = up ? Theme.brand : Theme.night
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    LiveHero(live: feed.live, cash: feed.cashout, up: up, header: header, catchingUp: store.catchingUp, onCashOut: { tab = .cashOut }, onAddFunds: { showAddFunds = true }, onLab: onLab)
                    VStack(spacing: 22) {
                        LiveTiles(live: feed.live, cash: feed.cashout, trades: feed.shownLiveTrades)
                            .padding(.top, -52)
                        StatusBanner()
                        PracticeSection(feed: feed)
                        ActivityPreview(feed: feed, onSeeAll: { tab = .activity })
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .redacted(reason: loading ? .placeholder : [])
                .allowsHitTesting(!loading)
            }
            // header colour runs up behind the status bar (and shows when pulling to refresh); page colour below
            .background {
                VStack(spacing: 0) { header.frame(height: 420); Theme.ground }.ignoresSafeArea()
            }
            .refreshable { await store.userRefresh() }
            .toolbar {
                if store.stale { ToolbarItem(placement: .topBarTrailing) { FreshnessPill(onDark: true) } }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(header, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(isPresented: $showAddFunds) { AddFundsSheet(live: feed.live) }
        }
        .animation(.easeInOut(duration: 1.6), value: up)
    }

    /// in profit = cashing out now would return more than was put in (falls back to the real P&L before that is known)
    static func inProfit(_ feed: Feed) -> Bool {
        if let c = feed.cashout, c.ready, let t = c.total { return t >= 0 }
        return (feed.live?.pnl ?? 0) >= 0
    }
}

// MARK: - Real money

private struct LiveHero: View {
    var live: LiveAccount?
    var cash: CashOutCheck?
    var up = true
    var header: Color = Theme.brand
    var catchingUp = false
    var onCashOut: () -> Void
    var onAddFunds: () -> Void
    var onLab: () -> Void = {}
    @State var copied = false  // not private: keeps the memberwise init visible

    var body: some View {
        let setUp = live?.isSetUp ?? false
        VStack(alignment: .leading, spacing: 20) {
            // Lab button sits in the hero, left edge in line with the balance below it
            Button(action: onLab) {
                Image(systemName: "flask.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.mint)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open the Lab")
            VStack(alignment: .leading, spacing: 6) {
                // only shown when something is off: trading live is the normal state and needs no label
                if !(live?.armed == true && setUp) {
                    Text(badge).font(.caption2.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .foregroundStyle(header)
                        .background(Color.white.opacity(0.7), in: Capsule())
                }
                // everything the account is worth now: SOL in the wallet + coins the bot is holding (not just the SOL)
                Text(setUp ? Fmt.usd(cash?.ready == true ? (cash?.worth ?? live?.walletUsd) : live?.walletUsd) : "Not set up")
                    .font(.system(size: setUp ? 50 : 36, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(Color.white)
                    .lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 6) {
                    Text(subline).font(.subheadline.weight(.semibold)).foregroundStyle(up ? Theme.mint : Theme.lossOnDark)
                    if catchingUp { ProgressView().controlSize(.mini).tint(Color.white.opacity(0.75)) }
                }
            }
            HStack(spacing: 10) {
                if setUp, let sol = profitSol {
                    // one tap copies the profit in SOL (same figure as "Amount to send" on the Cash out page)
                    Button { copy(sol) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            Text(copied ? "Copied \(sol) SOL" : "Cash out \(sol) SOL")
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(header)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityLabel("Copy \(sol) SOL to cash out")
                } else {
                    Button(action: onCashOut) {
                        Label(setUp ? "Cash out" : "Set up", systemImage: setUp ? "arrow.up" : "gearshape")
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(header)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 78)
        .frame(maxWidth: .infinity, alignment: .leading)
        // green only behind the hero (it scrolls with it); the tall strip above fills the pull-to-refresh overscroll
        .background(alignment: .top) {
            header.frame(height: 1200).offset(y: -1199)
        }
        .background(header)
    }

    /// profit above the money put in, as SOL text for a send field (nil when there is none)
    private var profitSol: String? {
        let c = cash?.ready == true ? cash : nil
        return Fmt.sol(c?.profitSol ?? live?.withdrawableSol)
    }

    private func copy(_ sol: String) {
        UIPasteboard.general.string = sol
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation { copied = false }
        }
    }

    private var badge: String {
        guard let live, live.isSetUp else { return "OFF" }
        return live.armed ? "LIVE" : "PAUSED"
    }

    private var subline: String {
        guard let live, live.isSetUp else { return "Add a wallet to trade real money" }
        if let cash, cash.ready {
            return "\(Fmt.money(cash.total)) if you cash out now"
        }
        let change: Double? = {
            guard let w = live.walletUsd, let d = live.deposit else { return nil }
            return w - d
        }()
        return "\(Fmt.money(change)) since deposit"
    }
}

private struct LiveTiles: View {
    var live: LiveAccount?
    var cash: CashOutCheck?
    var trades: [ExecTrade] = []

    var body: some View {
        HStack(spacing: 10) {
            tile(label: "Real trades", value: Fmt.int(live?.trades ?? 0),
                 note: tradesNote)
            tile(label: "Real P&L", value: Fmt.money(live?.pnl ?? 0), tone: .tone(live?.pnl),
                 note: pnlNote)
        }
    }

    /// pace of real trading from the actual trades: how many over how long, when the last one was, and what's open
    private var tradesNote: String {
        let times = trades.compactMap { $0.buyTs }.sorted()
        var parts: [String] = []
        if let open = live?.open, open > 0 { parts.append("\(Fmt.int(open)) open now") }
        if let first = times.first, let last = times.last {
            let span = Date().timeIntervalSince(first)
            let window = span < 3600 ? "\(max(1, Int(span / 60)))m" : "\(Int((span / 3600).rounded(.up)))h"
            parts.append("\(times.count) in the last \(window)")
            if (live?.open ?? 0) == 0 { parts.append("last \(Fmt.ago(last))") }
        }
        return parts.isEmpty ? "Waiting for the first signal" : parts.joined(separator: " · ")
    }

    /// what the profit means: return on the money that went into trades, and on the money put in
    private var pnlNote: String {
        guard let pnl = live?.pnl, let risked = live?.risked, risked > 0 else { return stopNote }
        var parts = ["\(Fmt.pct(pnl / risked * 100, digits: 0)) on \(Fmt.usd(risked, digits: 0)) traded"]
        if let put = cash?.putIn, put > 0 { parts.append("\(Fmt.pct(pnl / put * 100, digits: 1)) on your \(Fmt.usd(put, digits: 0))") }
        return parts.joined(separator: " · ")
    }

    /// the bot stops real trading when closed trades have lost 40% of the money put in
    private var stopNote: String {
        guard let put = cash?.putIn ?? live?.deposit, put > 0 else { return "Pauses itself after a 40% loss" }
        return "Pauses itself if trading loses 40% (\(Fmt.usd(put * 0.4, digits: 0)))"
    }

    private func tile(label: String, value: String, tone: Color = .primary, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
    }
}

// MARK: - Paper trading

/// Paper trading runs while real money is off: midnight-11 AM Pacific. At 11 AM real money takes over until midnight.
private struct PaperHours: View {
    var body: some View {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        let on = cal.component(.hour, from: .now) < 11
        return HStack(spacing: 6) {
            Circle().fill(on ? Color.gain : Color.secondary.opacity(0.5)).frame(width: 7, height: 7)
            Text(on ? "Trading now · stops at 11 AM when real money starts"
                    : "Off while real money trades · back at midnight")
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }
    }
}

private struct PracticeSection: View {
    var feed: Feed
    @AppStorage("practice.expanded.v2") private var expanded = false // folded by default

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Paper trading", pill: "Fake money")
            if let paper = feed.paper {
                Card {
                    PaperHours()
                    Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Balance").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                Text(Fmt.usd(paper.balance)).font(.system(size: 30, weight: .semibold, design: .rounded))
                                    .monospacedDigit().foregroundStyle(.primary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Fmt.money(paper.pnl)).font(.headline).monospacedDigit().foregroundStyle(Color.tone(paper.pnl))
                                Text("\(Fmt.pct(paper.returnPct)) since \(Fmt.usd(paper.bankroll, digits: 0))")
                                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            }
                            Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                .rotationEffect(.degrees(expanded ? 180 : 0)).padding(.leading, 4).padding(.bottom, 3)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(expanded ? "Hide details" : "Show details")
                    if expanded { details(paper) }
                }
            }
        }
    }

    @ViewBuilder
    private func details(_ paper: PaperAccount) -> some View {
        let series = feed.balanceSeries
        if series.count > 2 {
            Chart {
                ForEach(Array(series.enumerated()), id: \.offset) { _, p in
                    AreaMark(x: .value("Time", p.date), y: .value("Balance", p.balance))
                        .foregroundStyle(LinearGradient(colors: [Color.gain.opacity(0.18), .clear],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", p.date), y: .value("Balance", p.balance))
                        .foregroundStyle(Color.gain)
                        .interpolationMethod(.monotone)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 70)
        }
        HStack(spacing: 8) {
            mini(Fmt.int(paper.trades), "trades")
            mini(Fmt.share(paper.winRate), "win rate")
            mini(paper.sizePct.map { Fmt.share($0 * 100) } ?? Fmt.dash, "per trade")
        }
        if paper.twin {
            Divider()
            HStack(spacing: 10) {
                side("Real money", paper.livePnlSince, paper.liveTradesSince, tint: Theme.brand)
                side("Paper", paper.pnl, paper.trades, tint: .secondary)
            }
            Text("Same money and rules since \(Fmt.clock(paper.since)). The gap is what real trading costs: slower fills, fees, price impact.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else {
            Text("Follows \(feed.strategyName(paper.strategy)) on real Jupiter prices. No real money.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func side(_ label: String, _ pnl: Double?, _ trades: Double?, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(tint)
            Text(Fmt.money(pnl ?? 0)).font(.headline).monospacedDigit().foregroundStyle(Color.tone(pnl))
            Text("\(Fmt.int(trades ?? 0)) trades").font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mini(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.headline).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Activity

/// "NEW" pill for a trade bought less than a minute ago (live clock, so it disappears on its own)
private struct NewBadge: View {
    var buyTs: Date?
    var body: some View {
        if let buyTs, Date().timeIntervalSince(buyTs) < 60 {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                if ctx.date.timeIntervalSince(buyTs) < 60 {
                    Text("NEW").font(.caption2.weight(.heavy))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .foregroundStyle(Color.white)
                        .background(Color.gain, in: Capsule())
                        .accessibilityLabel("New trade, bought under a minute ago")
                }
            }
        }
    }
}

/// Always-visible age of a trade, counted from when it was bought ("42s", "12m", "3h"), ticking live
private struct TradeAge: View {
    var buyTs: Date?
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            Text(age(ctx.date)).font(.caption2.weight(.semibold)).monospacedDigit()
                .foregroundStyle(fresh(ctx.date) ? Color.gain : Color.secondary)
        }
    }
    private func fresh(_ now: Date) -> Bool { buyTs.map { now.timeIntervalSince($0) < 60 } ?? false }
    private func age(_ now: Date) -> String {
        guard let buyTs else { return Fmt.dash }
        let s = max(0, Int(now.timeIntervalSince(buyTs)))
        if s < 60 { return "bought \(s)s ago" }
        if s < 3600 { return "bought \(s / 60)m ago" }
        if s < 86400 { return "bought \(s / 3600)h \((s % 3600) / 60)m ago" }
        return "bought \(s / 86400)d ago"
    }
}

struct ActivityRow: View {
    var trade: ExecTrade
    var real: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(initials)
                .font(.caption.weight(.bold)).foregroundStyle(Theme.brand)
                .frame(width: 40, height: 40)
                .background(chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(trade.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                    RiskBadge(score: trade.risk, flags: trade.riskList)
                    NewBadge(buyTs: trade.buyTs)
                }
                if trade.isOpen && trade.buyTs != nil {
                    HoldClock(trade: trade)
                } else {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let after = afterText {
                    Text(after).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if trade.isOpen {
                    Text(Fmt.pct(trade.nowPct, digits: 0))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(trade.nowPct))
                    Text("\(Fmt.usd(trade.size)) · \(real ? "Real" : "Paper")").font(.caption2.weight(.semibold))
                        .foregroundStyle(real ? Theme.brandHi : Color.secondary)
                    TradeAge(buyTs: trade.buyTs)
                } else {
                    Text(Fmt.money(trade.pnl))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(trade.pnl))
                    Text(real ? "Real" : "Paper").font(.caption2.weight(.semibold))
                        .foregroundStyle(real ? Theme.brandHi : Color.secondary)
                    TradeAge(buyTs: trade.buyTs)
                }
            }
        }
        .padding(.vertical, 10)
    }

    private var initials: String {
        let letters = trade.symbol.uppercased().filter { $0.isLetter || $0.isNumber }
        return String(letters.prefix(2)).isEmpty ? "?" : String(letters.prefix(2))
    }

    private var chip: Color {
        if trade.isOpen { return Theme.chip }
        return (trade.pnl ?? 0) >= 0 ? Color.gain.opacity(0.14) : Color.loss.opacity(0.14)
    }

    /// "After sale: peaked +184% · 1h later −95%" (where the price went once the bot sold)
    private var afterText: String? {
        guard trade.status == "closed" else { return nil }
        var parts: [String] = []
        if let p = trade.afterPeakPct { parts.append("peaked \(Fmt.pct(p, digits: 0))") }
        if let h = trade.after1hPct { parts.append("1h later \(Fmt.pct(h, digits: 0))") }
        return parts.isEmpty ? nil : "After sale: " + parts.joined(separator: " · ")
    }

    private var detail: String {
        if trade.isOpen { return "Open · bought \(Fmt.ago(trade.buyTs))" }
        return "\(trade.exitReason ?? trade.status) · \(Fmt.ago(trade.sellTs))"
    }
}

private struct ActivityPreview: View {
    var feed: Feed
    var onSeeAll: () -> Void

    var body: some View {
        let rows = Array((feed.shownLiveTrades.map { ($0, true) } + feed.shownPaperTrades.map { ($0, false) }).prefix(6))
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(title: "Activity")
                Button("See all", action: onSeeAll).font(.subheadline.weight(.semibold))
            }
            Card {
                if rows.isEmpty {
                    Text("No trades yet. Signals come a few times an hour.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                            ActivityRow(trade: r.0, real: r.1)
                            if i < rows.count - 1 { Divider().padding(.leading, 52) }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Add funds

private struct AddFundsSheet: View {
    var live: LiveAccount?
    @Environment(\.dismiss) private var dismiss

    init(live: LiveAccount?) { self.live = live }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    CopyRow(label: "Bot wallet address (Solana)", value: live?.walletAddress,
                            hint: "Send SOL to this address on the Solana network, from Phantom or your exchange.")
                    Card(title: "Good to know") {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Send SOL only, on the Solana network.", systemImage: "checkmark.circle")
                            Label("Deposits are picked up automatically within a minute, so profit stays accurate.", systemImage: "arrow.down.circle")
                            Label("Trades grow with the balance: each one uses 10% of it.", systemImage: "chart.line.uptrend.xyaxis")
                        }
                        .font(.subheadline)
                    }
                }
                .padding(16)
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle("Add funds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Live hold timer for an open trade: "Held 19:23 of 45:00 · sells by 3:23 AM", ticking every second, with a bar that
/// fills toward the time limit. Only this small view redraws each second.
struct HoldClock: View {
    var trade: ExecTrade

    private static let clock: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let start = trade.buyTs ?? ctx.date
            let held = max(0, ctx.date.timeIntervalSince(start))
            let limit = (trade.holdLimitMin ?? 60) * 60
            VStack(alignment: .leading, spacing: 3) {
                Text(label(held: held, limit: limit, start: start))
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                ProgressView(value: min(held, limit), total: limit)
                    .tint(held >= limit * 0.85 ? .orange : Theme.brandHi)
                    .frame(maxWidth: 160)
            }
        }
    }

    private func label(held: TimeInterval, limit: TimeInterval, start: Date) -> String {
        let sellBy = Self.clock.string(from: start.addingTimeInterval(limit))
        if held >= limit { return "Held \(mmss(held)) · selling now (time limit)" }
        return "Held \(mmss(held)) of \(mmss(limit)) · sells by \(sellBy)"
    }

    private func mmss(_ t: TimeInterval) -> String {
        let s = Int(t)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
