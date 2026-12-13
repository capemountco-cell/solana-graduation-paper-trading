import Charts
import SwiftUI
import UIKit

// White redesign (build 47, user Dec 13: "similar to Robinhood just in white"): one big balance, a line chart with
// range buttons, plain list rows with coloured result pills, and a white tab bar of icons.

// MARK: - Balance chart

enum ChartRange: String, CaseIterable, Identifiable {
    case day = "1D", week = "1W", month = "1M", all = "ALL"
    var id: String { rawValue }
    var seconds: TimeInterval? {
        switch self {
        case .day: return 86_400
        case .week: return 7 * 86_400
        case .month: return 30 * 86_400
        case .all: return nil
        }
    }
    var label: String {
        switch self {
        case .day: return "Today"
        case .week: return "Past week"
        case .month: return "Past month"
        case .all: return "All time"
        }
    }
}

struct BalancePoint: Identifiable {
    var t: Date
    var v: Double
    var id: Date { t }
}

enum BalanceHistory {
    /// The balance over the range, rebuilt backwards from today's worth: before each closed real trade the balance was
    /// lower by that trade's result. Deposits and withdrawals are not in the feed, so they don't show as jumps.
    static func points(_ feed: Feed, worth: Double, range: ChartRange, now: Date = Date()) -> [BalancePoint] {
        let closed = feed.shownLiveTrades
            .filter { $0.status == "closed" && $0.sellTs != nil && $0.pnl != nil }
            .sorted { $0.sellTs! < $1.sellTs! }
        let start = range.seconds.map { now.addingTimeInterval(-$0) }
            ?? closed.first?.sellTs?.addingTimeInterval(-3600) ?? now.addingTimeInterval(-86_400)
        var v = worth
        var pts = [BalancePoint(t: now, v: worth)]
        for t in closed.reversed() {
            guard let ts = t.sellTs, ts > start else { break }
            pts.append(BalancePoint(t: ts, v: v))
            v -= t.pnl ?? 0
        }
        pts.append(BalancePoint(t: start, v: v))
        return pts.reversed()
    }
}

struct BalanceChart: View {
    var points: [BalancePoint]
    var color: Color

    var body: some View {
        let first = points.first?.v ?? 0
        let lo = points.map(\.v).min() ?? 0, hi = points.map(\.v).max() ?? 1
        let pad = max((hi - lo) * 0.15, max(abs(hi) * 0.01, 0.05))
        Chart {
            RuleMark(y: .value("Start", first))
                .foregroundStyle(Theme.borderHi)
                .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
            ForEach(points) { p in
                LineMark(x: .value("Time", p.t), y: .value("Balance", p.v))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
            if let last = points.last {
                PointMark(x: .value("Time", last.t), y: .value("Balance", last.v))
                    .foregroundStyle(color).symbolSize(40)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: (lo - pad)...(hi + pad))
        .accessibilityLabel("Balance chart")
    }
}

struct RangePicker: View {
    @Binding var range: ChartRange
    var color: Color

    var body: some View {
        HStack {
            ForEach(ChartRange.allCases) { r in
                let on = r == range
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.snappy(duration: 0.2)) { range = r }
                } label: {
                    Text(r.rawValue).font(.system(size: 13, weight: .bold))
                        .foregroundStyle(on ? Color.white : color)
                        .frame(minWidth: 48, minHeight: 32)
                        .background(on ? color : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                if r != ChartRange.allCases.last { Spacer(minLength: 0) }
            }
        }
    }
}

// MARK: - Rows

/// Coloured result pill: green up, orange down, grey for nothing yet.
struct ResultPill: View {
    var text: String
    var value: Double?
    var body: some View {
        Text(text).font(.system(size: 15, weight: .semibold)).monospacedDigit()
            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: 92, height: 36)
            .background(value.map { $0 > 0 ? Color.gain : ($0 < 0 ? Color.loss : Theme.sub) } ?? Theme.sub,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// Small line of a strategy's running result, with a dotted zero line.
struct Sparkline: View {
    var values: [Double]
    var color: Color
    var body: some View {
        GeometryReader { g in
            let lo = min(values.min() ?? 0, 0), hi = max(values.max() ?? 0, 0)
            let span = max(hi - lo, 0.0001)
            let y = { (v: Double) in g.size.height - CGFloat((v - lo) / span) * g.size.height }
            ZStack {
                Path { p in p.move(to: CGPoint(x: 0, y: y(0))); p.addLine(to: CGPoint(x: g.size.width, y: y(0))) }
                    .stroke(Theme.borderHi, style: StrokeStyle(lineWidth: 1, dash: [1, 3]))
                if values.count > 1 {
                    Path { p in
                        for (i, v) in values.enumerated() {
                            let pt = CGPoint(x: g.size.width * CGFloat(i) / CGFloat(values.count - 1), y: y(v))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text).font(.system(size: 24, weight: .semibold)).foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 28).padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ListRow<Trailing: View>: View {
    var title: String
    var sub: String
    var action: () -> Void
    @ViewBuilder var trailing: Trailing
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(sub).font(.system(size: 14)).foregroundStyle(Theme.sub).lineLimit(1)
                }
                Spacer(minLength: 8)
                trailing
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

// MARK: - Strategies

extension Strategy {
    /// average result per trade in percent (the feed gives dollars per $10 paper trade)
    var avgPct: Double? { avgPnl.map { $0 * 10 } }
    var isReal: Bool { id == LiveRules.realStrategy }
}

extension Feed {
    /// Home's strategies: the real-money one first, then its paper siblings
    var homeStrategies: [Strategy] {
        strategies.filter { $0.isReal || $0.id.hasPrefix(LiveRules.homeFamily) }
            .sorted { ($0.isReal ? 0 : 1, $0.id) < ($1.isReal ? 0 : 1, $1.id) }
    }
    /// a strategy's closed paper trades in the feed, oldest first, as percent results
    func paperResults(_ id: String) -> [PaperTrade] {
        trades.filter { $0.strategy == id && $0.pnl10 != nil }
            .sorted { ($0.exitTs ?? .distantPast) < ($1.exitTs ?? .distantPast) }
    }
}

private func running(_ trades: [PaperTrade]) -> [Double] {
    var sum = 0.0
    return [0] + trades.map { sum += ($0.pnl10 ?? 0) * 10; return sum }
}

struct StrategyDetailSheet: View {
    var strategy: Strategy
    var feed: Feed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let results = feed.paperResults(strategy.id)
        let tone = (strategy.avgPct ?? 0) < 0 ? Color.loss : Color.gain
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain).accessibilityLabel("Close").padding(.leading, -12)
                Text(strategy.isReal ? "REAL MONEY · \(Fmt.usd(LiveRules.buyUsd)) A TRADE" : "PAPER TEST")
                    .font(.system(size: 12, weight: .bold)).kerning(0.6).foregroundStyle(Theme.sub).padding(.top, 4)
                Text(strategy.name).font(.system(size: 26, weight: .semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                Text(Fmt.pct(strategy.avgPct)).font(.system(size: 36, weight: .medium)).monospacedDigit()
                    .foregroundStyle(Theme.text).padding(.top, 4)
                (Text("\((strategy.avgPct ?? 0) < 0 ? "▼" : "▲") average").foregroundStyle(tone).fontWeight(.semibold)
                 + Text(" of \(Fmt.int(strategy.trades)) paper trades · \(Fmt.share(strategy.winRate)) won").foregroundStyle(Theme.sub))
                    .font(.system(size: 14))
                if results.count > 1 {
                    let vals = running(results)
                    Chart {
                        RuleMark(y: .value("Zero", 0)).foregroundStyle(Theme.borderHi)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
                        ForEach(Array(vals.enumerated()), id: \.offset) { i, v in
                            LineMark(x: .value("Trade", i), y: .value("Total %", v)).foregroundStyle(tone)
                        }
                    }
                    .chartXAxis(.hidden).chartYAxis(.hidden)
                    .frame(height: 120).padding(.top, 16)
                    .accessibilityLabel("Running total of paper results")
                }
                SectionTitle(text: "How it trades")
                if strategy.isReal {
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 14) {
                        fact("Buy", Fmt.usd(LiveRules.buyUsd))
                        fact("Get $1 back", "at +50% (sells 70%)")
                        fact("Rest sells", "after 15 min")
                        fact("Emergency stop", "−30%")
                    }
                    .padding(.top, 6)
                } else if let d = strategy.desc {
                    Text(d).font(.system(size: 15)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
                }
                if !results.isEmpty {
                    SectionTitle(text: "Recent trades")
                    ForEach(Array(results.suffix(10).reversed())) { t in
                        let pct = (t.pnl10 ?? 0) * 10
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(t.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text)
                                Text(t.exitReason ?? Fmt.clock(t.exitTs)).font(.system(size: 14)).foregroundStyle(Theme.sub).lineLimit(1)
                            }
                            Spacer()
                            Text(Fmt.pct(pct)).font(.system(size: 16, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(Color.tone(pct))
                        }
                        .padding(.vertical, 12)
                        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
                    }
                }
            }
            .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 40)
        }
        .background(Theme.ground.ignoresSafeArea())
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 13)).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text)
        }
    }
}

// MARK: - Real money card

struct RealMoneyCard: View {
    var live: LiveAccount?
    var open: ExecTrade?
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: "bell").font(.system(size: 12, weight: .semibold)).kerning(0.6)
                    .foregroundStyle(Theme.sub)
                Text(message).font(.system(size: 17)).foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(open == nil ? "SEE RESULTS ›" : "VIEW TRADE ›").font(.system(size: 13, weight: .bold)).kerning(0.5)
                    .foregroundStyle(Theme.accent).padding(.top, 2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
        }
        .buttonStyle(.plain)
    }

    private var title: String {
        if let o = open { return "HOLDING \(o.symbol.uppercased()) · \(Fmt.ago(o.buyTs).uppercased())" }
        if live?.isSetUp != true { return "REAL MONEY · NOT SET UP" }
        return live?.armed == true ? "REAL MONEY · ON" : "REAL MONEY · PAUSED"
    }

    private var message: String {
        if let o = open {
            let back = o.stakeBack ? "Your $1 is back; the rest rides until 15 min."
                : "At +50% the bot sells 70% to get your $1 back; the rest sells at 15 min."
            return "Bought \(Fmt.usd(o.size)) of \(o.symbol). \(back)"
        }
        if live?.isSetUp != true { return "No wallet connected yet. Paper trading carries on." }
        if live?.armed != true { return "No real buys right now. Paper trading carries on." }
        return "Waiting for a coin up 50%+ in 5 minutes. Each buy is $1; at +50% the bot sells 70% to get the $1 back."
    }
}

// MARK: - Tab bar

struct WhiteTabBar: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack {
            item(.home, "Home", "chart.line.uptrend.xyaxis")
            item(.activity, "Trades", "square.grid.2x2")
            item(.lab, "Lab", "flask")
            item(.cashOut, "Cash out", "dollarsign.circle")
        }
        .padding(.horizontal, 12).padding(.top, 8)
        .background(Theme.ground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    private func item(_ t: AppTab, _ title: String, _ icon: String) -> some View {
        let on = tab == t
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            tab = t
        } label: {
            Image(systemName: icon).font(.system(size: 22, weight: on ? .bold : .regular))
                .foregroundStyle(on ? Theme.text : Theme.faint)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
