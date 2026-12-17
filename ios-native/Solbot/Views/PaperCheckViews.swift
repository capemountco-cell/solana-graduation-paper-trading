import SwiftUI

/// "Ready for real money?" (build 49, user Dec 17: "Is paper trading built into the app properly so I can see how things are
/// going with the 100 plus trades"). Real money stays off until a strategy passes two checks:
///   1. its last 100 paper trades average above 0%, still above 0% without the single best trade, with at most 30% going to
///      zero (feed `paper_check`; Dec 17, user: "keep a loss low but always obtain the major coins ... when we win we win big"), and
///   2. the test account, which trades on real Jupiter prices with no real money, agrees over 20+ trades (feed `paper_test`).
enum PaperCheck {
    static let testTradesNeeded = 20.0

    /// passing strategies first, then by average without the single best trade
    static func ranked(_ feed: Feed) -> [PaperCheckRow] {
        feed.paperCheck.sorted { ($0.passes ? 1 : 0, $0.avgWoTop1 ?? -.infinity) > ($1.passes ? 1 : 0, $1.avgWoTop1 ?? -.infinity) }
    }

    static func best(_ feed: Feed) -> PaperCheckRow? { ranked(feed).first }

    static func testAgrees(_ t: PaperTestRecord?) -> Bool {
        guard let t, let n = t.trades, let pnl = t.pnl else { return false }
        return n >= testTradesNeeded && pnl > 0
    }

    static func ready(_ feed: Feed) -> Bool {
        (best(feed)?.passes ?? false) && testAgrees(feed.paperTest)
    }

    static func testLine(_ t: PaperTestRecord?) -> String {
        guard let t, let n = t.trades, n > 0 else { return "Test account on real prices: no trades yet (needs \(Fmt.int(testTradesNeeded)))." }
        return "Test account on real prices: \(Fmt.money(t.pnl)) over \(Fmt.int(n)) trades, \(Fmt.int(t.wins)) won (needs \(Fmt.int(testTradesNeeded))+ trades and a profit)."
    }
}

/// Home card: the answer in one sentence, tap for the full list.
struct ReadyCheckCard: View {
    var feed: Feed
    var onTap: () -> Void

    var body: some View {
        let best = PaperCheck.best(feed)
        let ready = PaperCheck.ready(feed)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                Label(ready ? "READY FOR REAL MONEY? · YES" : "READY FOR REAL MONEY? · NOT YET",
                      systemImage: ready ? "checkmark.seal" : "hourglass")
                    .font(.system(size: 12, weight: .semibold)).kerning(0.6)
                    .foregroundStyle(ready ? Verdict.upText : Theme.sub)
                Text(message(best)).font(.system(size: 17)).foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(PaperCheck.testLine(feed.paperTest)).font(.system(size: 14)).foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text("SEE EVERY STRATEGY ›").font(.system(size: 13, weight: .bold)).kerning(0.5)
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

    private func message(_ best: PaperCheckRow?) -> String {
        guard let b = best else { return "Paper results are loading." }
        let lead = "\(b.name): \(Fmt.pct(b.avgPct)) a trade over its last \(Fmt.int(b.trades)) paper trades. Wins average \(Fmt.pct(b.avgWinPct)), losses \(Fmt.pct(b.avgLossPct))"
        if b.passes { return "\(lead). Paper check passed." }
        if (b.trades ?? 0) < 100 { return "\(lead). Needs 100 trades." }
        return "\(lead). Needs to stay above 0% without its best coin."
    }
}

/// Home list row: one strategy's 100-trade check.
struct PaperCheckRowView: View {
    var row: PaperCheckRow
    var action: () -> Void

    var body: some View {
        ListRow(title: row.name, sub: "Wins \(Fmt.pct(row.avgWinPct)) · losses \(Fmt.pct(row.avgLossPct)) · \(Fmt.share(row.doublePct)) doubled", action: action) {
            if row.passes {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.gain).accessibilityLabel("Passes")
            }
            ResultPill(text: Fmt.pct(row.avgPct), value: row.avgPct)
        }
    }
}

/// Full sheet: how the check works, the test account, and every strategy.
struct ReadyCheckSheet: View {
    var feed: Feed
    @Environment(\.dismiss) private var dismiss
    @State private var strategy: Strategy?

    var body: some View {
        let rows = PaperCheck.ranked(feed)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain).accessibilityLabel("Close").padding(.leading, -12)
                Text("PAPER TRADING").font(.system(size: 12, weight: .bold)).kerning(0.6).foregroundStyle(Theme.sub).padding(.top, 4)
                Text("Ready for real money?").font(.system(size: 26, weight: .semibold)).foregroundStyle(Theme.text).padding(.top, 4)
                Text(PaperCheck.ready(feed) ? "Yes: both checks pass." : "Not yet. Real money stays off.")
                    .font(.system(size: 17)).foregroundStyle(PaperCheck.ready(feed) ? Verdict.upText : Theme.text).padding(.top, 6)
                VStack(alignment: .leading, spacing: 10) {
                    step(1, "Small losses, big wins: a strategy's last 100 paper trades must average above 0%, still be above 0% without its single best coin, and no more than 30% of trades may go to zero.",
                         done: PaperCheck.best(feed)?.passes ?? false)
                    step(2, PaperCheck.testLine(feed.paperTest), done: PaperCheck.testAgrees(feed.paperTest))
                }
                .padding(.top, 14)
                SectionTitle(text: "Every strategy · last 100 trades")
                ForEach(rows) { r in
                    Button { strategy = feed.strategies.first { $0.id == r.id } } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(r.name).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text).lineLimit(2)
                                Spacer(minLength: 8)
                                if r.passes {
                                    Text("Passes").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Color.gain, in: Capsule())
                                }
                            }
                            HStack(spacing: 0) {
                                stat("Average", Fmt.pct(r.avgPct), r.avgPct)
                                stat("Without best", Fmt.pct(r.avgWoTop1), r.avgWoTop1)
                                stat("Avg win", Fmt.pct(r.avgWinPct), r.avgWinPct)
                                stat("Avg loss", Fmt.pct(r.avgLossPct), r.avgLossPct)
                            }
                            Text("\(Fmt.int(r.trades)) trades · \(Fmt.share(r.winPct)) won · \(Fmt.share(r.doublePct)) doubled · best \(Fmt.pct(r.bestPct, digits: 0)) · \(Fmt.share(r.zeroPct)) went to zero")
                                .font(.system(size: 13)).foregroundStyle(Theme.sub)
                        }
                        .padding(.vertical, 14).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
                }
                Text("Paper trades use no money. Percent results are per trade, after fees. \"Without best\" leaves out the single best trade, so one lucky coin can't carry a strategy.")
                    .font(.system(size: 13)).foregroundStyle(Theme.faint).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
        .background(Theme.ground.ignoresSafeArea())
        .sheet(item: $strategy) { StrategyDetailSheet(strategy: $0, feed: feed) }
    }

    private func step(_ n: Int, _ text: String, done: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? Color.gain : Theme.faint)
                .font(.system(size: 18)).accessibilityLabel(done ? "Passed" : "Not yet")
            Text(text).font(.system(size: 15)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func stat(_ label: String, _ value: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 16, weight: .semibold)).monospacedDigit().foregroundStyle(Color.tone(v))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
