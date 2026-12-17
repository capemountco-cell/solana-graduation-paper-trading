import Charts
import SwiftUI
import UIKit

/// Home, white redesign (build 47, user Dec 13: "similar to Robinhood just in white"): the balance, a line chart with
/// range buttons, cash ready to trade, the real-money card, open coins, Keep, the strategies and recent real trades.
struct HomeView: View {
    @Binding var tab: AppTab
    var onSearch: () -> Void = {}
    @EnvironmentObject private var store: FeedStore
    @State private var showResults = false
    @State private var detail: ExecTrade?
    @State private var strategy: Strategy?
    @State private var showCheck = false
    @State private var range: ChartRange = .day

    init(tab: Binding<AppTab>, onSearch: @escaping () -> Void = {}) { self._tab = tab; self.onSearch = onSearch }

    var body: some View {
        let feed = store.feed ?? .placeholder
        let loading = store.feed == nil
        let now = worth(feed) ?? 0
        let pts = BalanceHistory.points(feed, worth: now, range: range)
        let change = now - (pts.first?.v ?? now)
        let base = pts.first?.v ?? 0
        let tone = change < 0 ? Color.loss : Color.gain
        let open = feed.shownLiveTrades.filter { $0.isOpen }.sorted { ($0.buyTs ?? .distantPast) > ($1.buyTs ?? .distantPast) }
        let history = feed.shownLiveTrades.filter { $0.status == "closed" }
            .sorted { ($0.sellTs ?? .distantPast) > ($1.sellTs ?? .distantPast) }.prefix(8)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Solbot").font(.system(size: 30, weight: .semibold)).foregroundStyle(Theme.text)
                    Spacer()
                    statusChip(feed.live)
                    Button(action: onSearch) {
                        Image(systemName: "magnifyingglass").font(.system(size: 19, weight: .medium)).foregroundStyle(Theme.text)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Search trades")
                }
                if store.stale { FreshnessPill().padding(.top, 6) }
                StatusBanner().padding(.top, 6)
                Text(Fmt.usd(worth(feed))).font(.system(size: 40, weight: .medium)).tracking(-1).monospacedDigit()
                    .foregroundStyle(Theme.text).padding(.top, 4)
                (Text("\(change < 0 ? "▼" : "▲") \(Fmt.money(change)) (\(Fmt.pct(base > 0 ? change / base * 100 : 0, digits: 2))) ")
                    .foregroundStyle(tone).fontWeight(.semibold)
                 + Text(range.label).foregroundStyle(Theme.sub))
                    .font(.system(size: 15)).monospacedDigit()
                BalanceChart(points: pts, color: tone).frame(height: 190).padding(.top, 18)
                RangePicker(range: $range, color: tone).padding(.top, 14)
                Button { tab = .cashOut } label: {
                    HStack {
                        Text("Cash ready to trade").foregroundStyle(Theme.text)
                        Spacer()
                        Text(Fmt.usd(feed.live?.walletUsd)).fontWeight(.semibold).monospacedDigit().foregroundStyle(Theme.text)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
                    }
                    .font(.system(size: 16)).padding(.vertical, 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
                .padding(.top, 16)
                // build 51: while real money is off, the test account and the week's big paper winners come first
                if feed.live?.armed != true {
                    PaperTestCard(feed: feed) { detail = $0 }.padding(.top, 20)
                    BigWinsSection(feed: feed) { w in
                        if let s = feed.strategies.first(where: { $0.id == w.strategy }) { strategy = s } else { showCheck = true }
                    }
                }
                RealMoneyCard(live: feed.live, open: open.first) {
                    if let o = open.first { detail = o } else { showResults = true }
                }
                .padding(.top, 20)
                if !open.isEmpty {
                    SectionTitle(text: "Holdings")
                    ForEach(open) { t in
                        let pct = t.openPnl.flatMap { p in t.size.map { $0 > 0 ? p / $0 * 100 : 0 } } ?? t.nowPct
                        ListRow(title: t.symbol, sub: "\(Fmt.usd(t.size)) in · \(Fmt.ago(t.buyTs))", action: { detail = t }) {
                            ResultPill(text: Fmt.pct(pct), value: pct)
                        }
                    }
                    KeepCard(openCount: open.count, keepOn: feed.scoreboard?.keepOn ?? false).padding(.top, 12)
                }
                // Dec 17 (build 49): paper trading's 100-trade check replaces the "up 50% in 5 min" list; real money stays off
                // until a strategy passes it and the real-price test account agrees.
                ReadyCheckCard(feed: feed) { showCheck = true }.padding(.top, 20)
                if !feed.paperCheck.isEmpty {
                    SectionTitle(text: "Paper strategies")
                    ForEach(PaperCheck.ranked(feed).prefix(5)) { r in
                        PaperCheckRowView(row: r) {
                            if let s = feed.strategies.first(where: { $0.id == r.id }) { strategy = s } else { showCheck = true }
                        }
                    }
                    Button { showCheck = true } label: {
                        Text("See all \(feed.paperCheck.count) strategies ›").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.accent).padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                }
                if !history.isEmpty {
                    SectionTitle(text: "History")
                    ForEach(Array(history)) { t in
                        ListRow(title: "\(t.symbol) sold", sub: Fmt.clock(t.sellTs), action: { detail = t }) {
                            Text(Fmt.money(t.pnl)).font(.system(size: 16, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(Color.tone(t.pnl))
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
                        }
                    }
                }
                Button { showResults = true } label: {
                    HStack {
                        Text("Is it working?").font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
                    }
                    .padding(.vertical, 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, navClearance)
            .redacted(reason: loading ? .placeholder : [])
            .allowsHitTesting(!loading)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .refreshable { await store.userRefresh() }
        .sheet(isPresented: $showResults) { ResultsSheet(feed: feed) }
        .sheet(item: $detail) { TradeDetailSheet(trade: $0, feed: feed) }
        .sheet(item: $strategy) { StrategyDetailSheet(strategy: $0, feed: feed) }
        .sheet(isPresented: $showCheck) { ReadyCheckSheet(feed: feed) }
    }

    @ViewBuilder private func statusChip(_ live: LiveAccount?) -> some View {
        let on = live?.isSetUp == true && live?.armed == true
        Text(on ? "● Real money on" : (live?.isSetUp == true ? "● Paused" : "● Paper only"))
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(on ? Verdict.upText : Verdict.warnText)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(on ? Verdict.upFill : Verdict.warnFill, in: Capsule())
    }

    private func runningPct(_ trades: [PaperTrade]) -> [Double] {
        var sum = 0.0
        return [0] + trades.map { sum += ($0.pnl10 ?? 0) * 10; return sum }
    }

    /// wallet plus open coins at their sell value (cash-out numbers), else the wallet alone
    private func worth(_ feed: Feed) -> Double? {
        feed.cashout?.ready == true ? (feed.cashout?.worth ?? feed.live?.walletUsd) : feed.live?.walletUsd
    }

    /// paper trades closed today (Pacific), in dollars
    private func paperToday(_ feed: Feed) -> Double? {
        let closed = feed.shownPaperTrades.filter { $0.status == "closed" && PacificDay.isToday($0.sellTs) }
        return closed.isEmpty ? nil : closed.compactMap { $0.pnl }.reduce(0, +)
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

/// "● Trading · 1:01 PM" while real money is armed (it trades around the clock), "● Paused" when it isn't.
private struct LiveStatus: View {
    var live: LiveAccount?
    var body: some View {
        TimelineView(.everyMinute) { ctx in
            if live?.isSetUp != true {
                DotLabel(text: "Real money off", color: Theme.muted)
            } else if live?.armed != true {
                DotLabel(text: "Paused", color: .orange)
            } else {
                DotLabel(text: "Trading · \(PacificDay.time(ctx.date))", color: Color.gain)
            }
        }
    }
    static func pacificHour(_ d: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return cal.component(.hour, from: d)
    }
}

extension Date.FormatStyle {
    func inZone(_ tz: TimeZone) -> Date.FormatStyle { var f = self; f.timeZone = tz; return f }
}

// MARK: - Real money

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
                        Circle().fill(it.value >= 0 ? it.color : Theme.faint).frame(width: 7, height: 7)
                        Mono(it.id, size: 10).lineLimit(1)
                    }
                }
            }
        }
    }
}

// MARK: - Paper trading

/// Paper trading runs all day on real Jupiter prices next to real money (the dry twin), with no real money.
private struct PaperHours: View {
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(Color.gain).frame(width: 7, height: 7)
            Text("Best strategy, same starting money · no real money")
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
                side("Real money today", paper.livePnlSince, paper.liveTradesSince, tint: Color.gain)
                side("Paper today", paper.pnl, paper.trades, tint: .secondary)
            }
            // challenger (user, Dec 8; Dec 17: starts at $50 or the real balance if more, picked by the 100-trade check)
            Text("Restarts every midnight at \(Fmt.usd(paper.bankroll)) and trades \(feed.strategyName(paper.strategy)) at \(paper.sizePct.map { Fmt.share($0 * 100) } ?? Fmt.dash) per trade on real prices: the paper strategy with the best last 100 trades, selling like paper does (−22% stop, trail, no early profit-taking).")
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
                    if real && trade.stakeBack { Pill(text: "RETURNED", color: Verdict.upText) }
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
                if trade.isOpen && real, let usd = trade.openPnl {
                    // real money in dollars (what you'd have if sold now, take-back included), the percent below it
                    Text(Fmt.money(usd))
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(usd))
                } else if trade.isOpen {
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
    /// real trades open the trade detail sheet (light redesign)
    var onTap: ((ExecTrade) -> Void)? = nil
    var body: some View {
        VStack(spacing: 0) {
            if rows.isEmpty {
                Mono(empty, size: 12).frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                if r.1, let onTap {
                    Button { onTap(r.0) } label: { ActivityRow(trade: r.0, real: r.1).contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityHint("Opens the trade")
                } else {
                    ActivityRow(trade: r.0, real: r.1)
                }
                if i < rows.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .emberSurface()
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
