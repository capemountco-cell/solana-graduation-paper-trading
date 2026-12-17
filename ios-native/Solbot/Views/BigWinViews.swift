import SwiftUI

/// Build 51 (user, Dec 17: "capture a winner like that 800% winner ... I don't see any of this"): while real money is off,
/// Home shows the test account (real Jupiter prices, no real money, restarts every midnight Pacific) and the week's
/// biggest paper winners, with what the test account made on each one.

/// The test account: balance, today's result and its trades.
struct PaperTestCard: View {
    var feed: Feed
    var onTrade: (ExecTrade) -> Void

    var body: some View {
        let test = feed.paper
        let trades = feed.paperTrades.filter { !Feed.hiddenStatuses.contains($0.status) }
            .sorted { ($0.buyTs ?? .distantPast) > ($1.buyTs ?? .distantPast) }
        let openPnl = trades.filter { $0.isOpen }.compactMap { $0.openPnl }.reduce(0, +)
        let pnl = (test?.pnl ?? 0) + openPnl
        let name = feed.paperCheck.first { $0.id == test?.strategy }?.name ?? test?.strategy ?? "—"
        VStack(alignment: .leading, spacing: 8) {
            Label("PAPER TEST · REAL PRICES, NO REAL MONEY", systemImage: "testtube.2")
                .font(.system(size: 12, weight: .semibold)).kerning(0.6).foregroundStyle(Theme.sub)
            HStack(alignment: .firstTextBaseline) {
                Text(Fmt.usd(test?.balance.map { $0 + openPnl })).font(.system(size: 34, weight: .medium)).monospacedDigit()
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Text("\(Fmt.money(pnl)) today").font(.system(size: 17, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(Color.tone(pnl))
            }
            Text("Started today at \(Fmt.usd(test?.bankroll)) · \(name) · \(Fmt.int(test?.trades)) trades, \(Fmt.int(test?.wins)) won")
                .font(.system(size: 14)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
            if trades.isEmpty {
                Text("No trades yet today. It buys when the strategy finds a coin, the same moment paper does.")
                    .font(.system(size: 14)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(trades.prefix(6)) { t in
                    Button { onTrade(t) } label: {
                        HStack {
                            Text(t.symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                            Text(t.isOpen ? "open · \(Fmt.ago(t.buyTs))" : Fmt.clock(t.sellTs))
                                .font(.system(size: 13)).foregroundStyle(Theme.sub).lineLimit(1)
                            Spacer(minLength: 8)
                            if t.isOpen {
                                Text(Fmt.pct(t.nowPct)).fontWeight(.semibold).foregroundStyle(Color.tone(t.nowPct))
                            } else {
                                Text(Fmt.money(t.pnl)).fontWeight(.semibold).foregroundStyle(Color.tone(t.pnl))
                            }
                        }
                        .font(.system(size: 15)).monospacedDigit().padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
        .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
    }
}

/// The week's biggest paper winners (passing strategies only, one row per coin).
struct BigWinsSection: View {
    var feed: Feed
    var onTap: (BigWin) -> Void

    var body: some View {
        if !feed.bigWins.isEmpty {
            SectionTitle(text: "Big paper winners this week")
            Text("The coins that pay for all the small losses. Paper sells 25% below the peak, so it keeps most of a big run.")
                .font(.system(size: 14)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            ForEach(feed.bigWins) { w in
                ListRow(title: w.symbol, sub: sub(w), action: { onTap(w) }) {
                    ResultPill(text: Fmt.pct(w.pnlPct, digits: 0), value: w.pnlPct)
                }
            }
        }
    }

    private func sub(_ w: BigWin) -> String {
        let peak = "peak \(Fmt.pct(w.peakPct, digits: 0))"
        let mins = (w.entry != nil && w.exit != nil) ? " · \(Int(w.exit!.timeIntervalSince(w.entry!) / 60)) min" : ""
        let test = w.testPct.map { "test account \(Fmt.pct($0, digits: 0))" } ?? "test account didn't buy it"
        return "\(peak)\(mins) · \(test)"
    }
}
