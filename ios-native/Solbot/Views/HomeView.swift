import Charts
import SwiftUI
import UIKit

/// Overview (Ember layout): logo row, "Overview" breadcrumb with the live status, day heading, the "Worth now" card,
/// open trades / loss stop tiles, the glowing strategy curves, then paper trading and the latest trades.
struct HomeView: View {
    @Binding var tab: AppTab
    var onSearch: () -> Void = {}
    @EnvironmentObject private var store: FeedStore

    init(tab: Binding<AppTab>, onSearch: @escaping () -> Void = {}) { self._tab = tab; self.onSearch = onSearch }

    var body: some View {
        let feed = store.feed ?? .placeholder
        let loading = store.feed == nil
        ScrollView {
            VStack(spacing: 14) {
                TopBar(onSearch: onSearch, onLab: { tab = .lab })
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .medium))
                        Text("Overview").font(.subheadline)
                        Spacer()
                        if store.stale { FreshnessPill() } else { LiveStatus(live: feed.live) }
                    }
                    .foregroundStyle(Theme.muted)
                    DayHeading()
                }
                StatusBanner()
                WorthCard(live: feed.live, cash: feed.cashout, catchingUp: store.error != nil, onTap: { tab = .cashOut })
                HStack(spacing: 10) {
                    OpenTile(live: feed.live, trades: feed.shownLiveTrades, paperOpen: feed.open.count)
                    LossStopTile(live: feed.live, cash: feed.cashout)
                }
                OpenTradesCard(feed: feed, onSeeAll: { tab = .activity })
                ActivityPreview(feed: feed, onSeeAll: { tab = .activity })
                PracticeSection(feed: feed)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, navClearance)
            .redacted(reason: loading ? .placeholder : [])
            .allowsHitTesting(!loading)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .refreshable { await store.userRefresh() }
    }
}

/// Solbot logo + name on the left, search and Lab buttons on the right.
private struct TopBar: View {
    var onSearch: () -> Void
    var onLab: () -> Void
    var body: some View {
        HStack {
            HStack(spacing: 10) {
                SolbotMark().frame(width: 22, height: 22)
                Text("Solbot").font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.text)
            }
            Spacer()
            HStack(spacing: 8) {
                IconButton(icon: "magnifyingglass", label: "Search trades", action: onSearch)
                IconButton(icon: "flask", label: "Open the Lab", action: onLab)
            }
        }
        .frame(height: 44)
    }
}

/// Two facing half-discs: the Solbot mark.
struct SolbotMark: View {
    var color: Color = Theme.text
    var body: some View {
        GeometryReader { g in
            let s = g.size.width / 24
            Path { p in
                p.move(to: CGPoint(x: 10.5 * s, y: 4 * s))
                p.addArc(center: CGPoint(x: 10.5 * s, y: 12 * s), radius: 8 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
                p.closeSubpath()
                p.move(to: CGPoint(x: 13.5 * s, y: 4 * s))
                p.addArc(center: CGPoint(x: 13.5 * s, y: 12 * s), radius: 8 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                p.closeSubpath()
            }
            .fill(color)
        }
        .accessibilityHidden(true)
    }
}

/// "● Live · 11 AM–12 AM" while real money trades; "● Paper · until 11 AM" otherwise.
private struct LiveStatus: View {
    var live: LiveAccount?
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            let liveHours = Self.pacificHour(ctx.date) >= LiveRules.liveStartHour
            if live?.isSetUp != true {
                DotLabel(text: "Real money off", color: Theme.muted)
            } else if live?.armed != true {
                DotLabel(text: "Paused", color: .orange)
            } else if liveHours {
                DotLabel(text: "Live · 11 AM–12 AM", color: Color.gain)
            } else {
                DotLabel(text: "Paper · live at 11 AM", color: StrategyColor.blue)
            }
        }
    }
    static func pacificHour(_ d: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return cal.component(.hour, from: d)
    }
}

/// "Friday Dec 5": weekday in white, date in grey (Pacific time), redraws itself at midnight.
private struct DayHeading: View {
    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let tz = TimeZone(identifier: "America/Los_Angeles") ?? .current
            let day = ctx.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US")).inZone(tz))
            let date = ctx.date.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")).inZone(tz))
            (Text(day).foregroundColor(Theme.text) + Text(" " + date).foregroundColor(Theme.faint))
                .font(.system(size: 40, weight: .medium)).tracking(-1.2)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

extension Date.FormatStyle {
    func inZone(_ tz: TimeZone) -> Date.FormatStyle { var f = self; f.timeZone = tz; return f }
}

// MARK: - Real money

/// "Worth now $90.24 / −$30.03 if you cash out", with the tilted wallet cards showing the SOL in the wallet.
private struct WorthCard: View {
    var live: LiveAccount?
    var cash: CashOutCheck?
    var catchingUp = false
    var onTap: () -> Void

    var body: some View {
        let setUp = live?.isSetUp ?? false
        let ready = cash?.ready == true
        Button(action: onTap) {
            ZStack(alignment: .topLeading) {
                WalletCards(sol: walletSol)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: 18, y: 18)
                VStack(alignment: .leading, spacing: 6) {
                    Text(setUp ? "Worth now" : "Real money").font(.subheadline).foregroundStyle(Theme.sub)
                    Text(setUp ? Fmt.usd(ready ? (cash?.worth ?? live?.walletUsd) : live?.walletUsd) : "Not set up")
                        .font(.system(size: setUp ? 38 : 30, weight: .semibold)).tracking(-0.8)
                        .monospacedDigit().foregroundStyle(Theme.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    HStack(spacing: 6) {
                        subline
                        // only while refreshes are failing (connection trouble), never on a normal refresh
                        if catchingUp { ProgressView().controlSize(.mini).tint(Theme.muted) }
                    }
                }
                .frame(maxWidth: 210, alignment: .leading)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .emberSurface()
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens Cash out")
    }

    @ViewBuilder
    private var subline: some View {
        if let live, live.isSetUp {
            if let cash, cash.ready {
                (Text(Fmt.money(cash.total)).foregroundColor(Color.tone(cash.total)) + Text(" if you cash out").foregroundColor(Theme.muted))
                    .font(.system(size: 12, design: .monospaced)).monospacedDigit()
            } else {
                let change: Double? = { guard let w = live.walletUsd, let d = live.deposit else { return nil }; return w - d }()
                (Text(Fmt.money(change)).foregroundColor(Color.tone(change)) + Text(" since deposit").foregroundColor(Theme.muted))
                    .font(.system(size: 12, design: .monospaced)).monospacedDigit()
            }
        } else {
            Mono("Add a wallet to trade real money", size: 12)
        }
    }

    /// SOL the account is worth (wallet + coins held), shown on the front card
    private var walletSol: String? {
        guard let usd = cash?.ready == true ? cash?.worth : live?.walletUsd, let p = cash?.solUsd ?? live?.solUsd, p > 0 else { return nil }
        return String(format: "%.2f SOL", usd / p)
    }
}

/// Two stacked, tilted charcoal cards (the Ember card graphic) with the Solbot mark and the SOL amount.
private struct WalletCards: View {
    var sol: String?
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0x1D1D1F))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x2E2E31), lineWidth: 1))
                .frame(width: 150, height: 96)
                .rotationEffect(.degrees(-12))
                .offset(x: 6, y: -26)
                .shadow(color: .black.opacity(0.55), radius: 20, y: 18)
            VStack(alignment: .leading) {
                HStack {
                    RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0x9A9893)).frame(width: 26, height: 20)
                    Spacer()
                    SolbotMark(color: Color(hex: 0xCFCDC8)).frame(width: 16, height: 16)
                }
                Spacer()
                Mono(sol ?? "", color: Color(hex: 0xBDBBB6)).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(14)
            .frame(width: 150, height: 96)
            .background(Color(hex: 0x232325), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x38383B), lineWidth: 1))
            .rotationEffect(.degrees(-8))
            .shadow(color: .black.opacity(0.6), radius: 20, y: 18)
        }
        .frame(width: 150, height: 96)
        .accessibilityHidden(true)
    }
}

/// "Open trades 00": real trades open now (two digits, like the Ember plan count), with the pace of trading below.
private struct OpenTile: View {
    var live: LiveAccount?
    var trades: [ExecTrade]
    var paperOpen: Int

    var body: some View {
        let open = Int(live?.open ?? 0)
        BigStat(label: "Open trades", value: String(format: "%02d", open), note: note)
    }

    private var note: String {
        let times = trades.compactMap { $0.buyTs }.sorted()
        if let last = times.last, (live?.open ?? 0) == 0 { return "last buy \(Fmt.ago(last))" }
        if paperOpen > 0 { return "\(paperOpen) on paper" }
        return "\(Fmt.int(live?.trades ?? 0)) real trades so far"
    }
}

/// "Loss stop $37 · room left": how much more trading can lose before real money pauses itself.
private struct LossStopTile: View {
    var live: LiveAccount?
    var cash: CashOutCheck?

    var body: some View {
        let pct = LiveRules.lossStopPct
        if let put = cash?.putIn ?? live?.deposit, put > 0 {
            let room = max(0, put * pct + min(0, live?.pnl ?? 0))
            BigStat(label: "Loss stop", value: Fmt.usd(room, digits: 0),
                    tone: room < put * pct * 0.25 ? Color.loss : Theme.text,
                    note: "room left · \(Int(pct * 100))%")
        } else {
            BigStat(label: "Loss stop", value: "\(Int(pct * 100))%", note: "of the money put in")
        }
    }
}

/// "Strategies": the glowing curves, one per strategy, height = average result per trade.
private struct StrategyChartCard: View {
    var lab: [LabStrategy]
    var onLab: () -> Void

    var body: some View {
        let live = lab.first { $0.isLive }
        let items = Array(lab.filter { $0.avgPct != nil }
            .sorted { ($0.isLive ? 1 : 0, $0.avgPct ?? 0) > ($1.isLive ? 1 : 0, $1.avgPct ?? 0) }
            .prefix(8))
            .map { GlowCurves.Item(id: $0.name, value: $0.avgPct ?? 0, color: StrategyColor.of($0.id)) }
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Strategies · avg per trade").font(.subheadline).foregroundStyle(Theme.sub)
                Spacer()
                Button("Lab ›", action: onLab).font(.footnote).foregroundStyle(Theme.sub)
            }
            Text(Fmt.pct(live?.avgPct, digits: 0)).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                .foregroundStyle(Theme.text).padding(.top, 4)
            (Text("real money").foregroundColor(Color.gain) + Text(" · \(live?.name ?? "live strategy")").foregroundColor(Theme.muted))
                .font(.system(size: 11, design: .monospaced)).lineLimit(1).padding(.top, 2)
            if items.isEmpty {
                Mono("No strategy results yet.").padding(.vertical, 20)
            } else {
                GlowCurves(items: items).padding(.top, 10)
                LegendDots(items: Array(items.prefix(5))).padding(.top, 8)
            }
        }
        .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)
        .emberSurface()
    }
}

/// Colour key under the curves: dot + short name.
struct LegendDots: View {
    var items: [GlowCurves.Item]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(items) { it in
                    HStack(spacing: 5) {
                        Circle().fill(it.value >= 0 ? it.color : Color(hex: 0x5C5B58)).frame(width: 7, height: 7)
                        Mono(it.id, size: 10).lineLimit(1)
                    }
                }
            }
        }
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
            SectionHeader(title: "Paper trading", pill: "fake money")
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
                side("Real money", paper.livePnlSince, paper.liveTradesSince, tint: Color.gain)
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
                    Pill(text: "NEW", color: StrategyColor.green, solid: true)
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
            Mono(age(ctx.date), color: fresh(ctx.date) ? Color.gain : Theme.muted)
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

/// One trade in the Ember list: strategy dot, coin + badges, mono reason line, P&L and age on the right.
struct ActivityRow: View {
    var trade: ExecTrade
    var real: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(real ? StrategyColor.yellow : StrategyColor.purple)
                .frame(width: 8, height: 8).padding(.top, 7)
                .accessibilityLabel(real ? "Real money" : "Paper")
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(trade.symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    NewBadge(buyTs: trade.buyTs)
                    RiskBadge(score: trade.risk, flags: trade.riskList)
                }
                if trade.isOpen && trade.buyTs != nil {
                    HoldClock(trade: trade)
                } else {
                    Mono(detail).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                if trade.isOpen {
                    Text(Fmt.pct(trade.nowPct, digits: 0))
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(trade.nowPct))
                } else {
                    Text(Fmt.money(trade.pnl))
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(trade.pnl))
                }
                TradeAge(buyTs: trade.buyTs)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }

    /// "stop (−20%) · after: peak +274%", "holding · real price +18%"
    private var detail: String {
        if trade.isOpen { return "holding · \(Fmt.usd(trade.size)) \(real ? "real" : "paper")" }
        var parts = [trade.exitReason ?? trade.status]
        if trade.status == "closed" {
            if let p = trade.afterPeakPct { parts.append("after: peak \(Fmt.pct(p, digits: 0))") }
            else if let h = trade.after1hPct { parts.append("1h later \(Fmt.pct(h, digits: 0))") }
        }
        if !real { parts.append("paper") }
        return parts.joined(separator: " · ")
    }
}

/// A list card of trades with hairline separators between rows.
struct TradeList: View {
    var rows: [(ExecTrade, Bool)]
    var empty: String
    var body: some View {
        VStack(spacing: 0) {
            if rows.isEmpty {
                Mono(empty, size: 12).frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                ActivityRow(trade: r.0, real: r.1)
                if i < rows.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .emberSurface()
    }
}

/// Open trades right now (real money first, then paper), each with its live result and hold clock.
/// Replaces the strategy curves on Overview; the curves stay in the Lab.
private struct OpenTradesCard: View {
    var feed: Feed
    var onSeeAll: () -> Void

    var body: some View {
        let rows = (feed.shownLiveTrades.filter { $0.isOpen }.map { ($0, true) }
            + feed.shownPaperTrades.filter { $0.isOpen }.map { ($0, false) })
            .sorted { ($0.1 ? 1 : 0, $0.0.buyTs ?? .distantPast) > ($1.1 ? 1 : 0, $1.0.buyTs ?? .distantPast) }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Mono("Open trades · \(rows.count)", size: 12)
                Spacer()
                Button("All trades ›", action: onSeeAll).font(.footnote).foregroundStyle(Theme.sub)
            }
            .padding(.horizontal, 4)
            TradeList(rows: rows, empty: "Nothing open right now. The bot buys on the next signal.")
        }
    }
}

private struct ActivityPreview: View {
    var feed: Feed
    var onSeeAll: () -> Void

    var body: some View {
        let rows = Array((feed.shownLiveTrades.map { ($0, true) } + feed.shownPaperTrades.map { ($0, false) })
            .sorted { ($0.0.buyTs ?? .distantPast) > ($1.0.buyTs ?? .distantPast) }
            .prefix(5))
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Mono("Latest trades", size: 12)
                Spacer()
                Button("See all ›", action: onSeeAll).font(.footnote).foregroundStyle(Theme.sub)
            }
            .padding(.horizontal, 4)
            TradeList(rows: rows, empty: "No trades yet. Signals come a few times an hour.")
        }
    }
}

// MARK: - Add funds

struct AddFundsSheet: View {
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
