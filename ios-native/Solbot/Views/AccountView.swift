import Charts
import SwiftUI
import UIKit

struct AccountView: View {
    var body: some View {
        Screen(title: "Solbot") { feed in
            if let paper = feed.paper {
                BalanceCard(paper: paper, feed: feed)
                if feed.balanceSeries.count > 1 {
                    BalanceChart(points: feed.balanceSeries, start: paper.bankroll ?? 0)
                }
                QuoteGapCard(paper: paper)
                RecentTradesCard(trades: feed.paperTrades)
            } else {
                ContentUnavailableView("No account yet", systemImage: "tray")
            }
        }
    }
}

private struct BalanceCard: View {
    var paper: PaperAccount
    var feed: Feed

    var body: some View {
        Card {
            HStack {
                Text("Paper account").font(.headline)
                Spacer()
                Pill(text: "Fake money", color: .secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(Fmt.usd(paper.balance))
                    .font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                HStack(spacing: 6) {
                    Text(Fmt.money(paper.pnl)).foregroundStyle(Color.tone(paper.pnl))
                    Text("(\(Fmt.pct(paper.returnPct)))").foregroundStyle(Color.tone(paper.pnl))
                    Text("since \(Fmt.usd(paper.bankroll, digits: 0))").foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.medium)).monospacedDigit()
            }
            HStack(spacing: 8) {
                StatTile(label: "Trades", value: Fmt.int(paper.trades))
                StatTile(label: "Win rate", value: Fmt.share(paper.winRate))
                StatTile(label: "Open", value: Fmt.int(paper.open))
            }
            VStack(alignment: .leading, spacing: 4) {
                Label(feed.strategyName(paper.strategy), systemImage: "bolt.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(StrategyColor.of(paper.strategy ?? ""))
                Text(sizingLine).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var sizingLine: String {
        let size = paper.sizePct.map { "\(Fmt.share($0 * 100)) of the balance per trade" } ?? "Fixed size per trade"
        let open = paper.maxOpen.map { ", up to \(Fmt.int($0)) open" } ?? ""
        return "\(size)\(open). Priced with real Jupiter quotes; no wallet, no real money. Last run \(Fmt.ago(paper.lastRun))."
    }
}

private struct BalanceChart: View {
    var points: [(date: Date, balance: Double)]
    var start: Double

    var body: some View {
        Card(title: "Balance", subtitle: "After each closed trade") {
            Chart {
                RuleMark(y: .value("Start", start))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                ForEach(Array(points.enumerated()), id: \.offset) { _, p in
                    AreaMark(x: .value("Time", p.date), y: .value("Balance", p.balance))
                        .foregroundStyle(LinearGradient(colors: [Color.gain.opacity(0.25), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", p.date), y: .value("Balance", p.balance))
                        .foregroundStyle(Color.gain)
                        .interpolationMethod(.monotone)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxis {
                AxisMarks(position: .leading) { v in
                    AxisGridLine()
                    AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.usd(d, digits: 0)) } }
                }
            }
            .frame(height: 180)
        }
    }
}

private struct QuoteGapCard: View {
    var paper: PaperAccount

    var body: some View {
        let gap: Double? = {
            guard let r = paper.realSameTrades, let p = paper.paperSameTrades else { return nil }
            return r - p
        }()
        Card(title: "Real quotes vs paper", subtitle: "Same trades: what real Jupiter quotes got minus what paper prices said") {
            HStack(spacing: 8) {
                StatTile(label: "Real quotes", value: Fmt.money(paper.realSameTrades), tone: .tone(paper.realSameTrades))
                StatTile(label: "Paper", value: Fmt.money(paper.paperSameTrades), tone: .tone(paper.paperSameTrades))
                StatTile(label: "Gap", value: Fmt.money(gap), tone: .tone(gap))
            }
        }
    }
}

private struct RecentTradesCard: View {
    var trades: [ExecTrade]

    var body: some View {
        Card(title: "Recent trades", subtitle: "Newest first") {
            if trades.isEmpty {
                Text("No trades yet. Signals come a few times an hour.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(trades.prefix(25))) { t in
                        TradeRow(trade: t)
                        if t.id != trades.prefix(25).last?.id { Divider() }
                    }
                }
            }
        }
    }
}

private struct TradeRow: View {
    var trade: ExecTrade

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(trade.symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if trade.isOpen {
                    Pill(text: "Open", color: .blue)
                } else {
                    Text(Fmt.money(trade.pnl)).font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(trade.pnl))
                }
                Text("\(Fmt.usd(trade.size)) in").font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .padding(.vertical, 8)
    }

    private var detail: String {
        if trade.isOpen { return "Bought \(Fmt.ago(trade.buyTs))" }
        let why = trade.exitReason ?? trade.status
        return "\(why) · \(Fmt.ago(trade.sellTs))"
    }
}
