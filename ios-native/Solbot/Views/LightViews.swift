import SwiftUI
import UIKit

// Light redesign (build 40, user Dec 7: "redesign the entire app to be more like the attached references"): a centred
// big thin number with pill chips, a segmented window switch, a black pill action, strategy cards with per-trade bars,
// the "Is it working?" screen with a teal header, and a trade detail sheet. Real money only; numbers from the feed.

/// "S" avatar, name and live line on the left; round search and alerts buttons on the right.
struct LightHeader: View {
    var live: LiveAccount?
    var onSearch: () -> Void
    var onAlerts: () -> Void

    var body: some View {
        HStack {
            HStack(spacing: 10) {
                Text("S").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.onSelected)
                    .frame(width: 36, height: 36).background(Theme.selected, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Solbot").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                    TimelineView(.everyMinute) { ctx in
                        HStack(spacing: 5) {
                            Circle().fill(statusColor).frame(width: 7, height: 7)
                            Text(statusText(ctx.date)).font(.system(size: 12)).foregroundStyle(Theme.sub)
                        }
                    }
                }
            }
            Spacer()
            HStack(spacing: 8) {
                round("magnifyingglass", "Search trades", onSearch)
                round("bell", "Alerts", onAlerts)
            }
        }
        .frame(height: 44)
    }

    private var statusColor: Color {
        live?.isSetUp != true ? Theme.faint : live?.armed == true ? Color.gain : .orange
    }
    private func statusText(_ d: Date) -> String {
        if live?.isSetUp != true { return "Real money off" }
        return live?.armed == true ? "Trading · \(PacificDay.time(d))" : "Paused"
    }
    private func round(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .regular)).foregroundStyle(Theme.text)
                .frame(width: 44, height: 44).background(Theme.card, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The one number: today / since the last rule change / all time, centred, thin, with a pill chip under it.
struct LightHero: View {
    var sb: Scoreboard?
    @AppStorage("home.window.v1") private var window = 0

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                Text(label).font(.system(size: 14)).foregroundStyle(Theme.sub)
                Text(Fmt.money(value))
                    .font(.system(size: 60, weight: .light)).tracking(-2).monospacedDigit()
                    .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.5)
                HStack(spacing: 6) {
                    Image(systemName: (value ?? 0) >= 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill").font(.system(size: 8))
                    Text(chip).font(.system(size: 13))
                }
                .padding(.horizontal, 12).padding(.vertical, 5)
                .foregroundStyle((value ?? 0) >= 0 ? Verdict.upText : Verdict.downText)
                .background((value ?? 0) >= 0 ? Verdict.upFill : Verdict.downFill, in: Capsule())
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            HStack(spacing: 4) {
                seg(0, "Today"); seg(1, "Since change"); seg(2, "All time")
            }
            .padding(4)
            .background(Color(hex: 0xE9EBF0), in: Capsule())
        }
    }

    private var value: Double? {
        switch window { case 1: return sb?.sinceUsd; case 2: return sb?.allTimeUsd; default: return sb?.todayTotal }
    }
    private var label: String {
        switch window {
        case 1: return "\(sb?.sinceLabel ?? "Since the last change")\(sb?.sinceTs.map { " · since \(PacificDay.time($0))" } ?? "")"
        case 2: return "All time · real money"
        default: return "Today · if you sold everything now"
        }
    }
    private var chip: String {
        switch window {
        case 1: return "\(Fmt.int(sb?.sinceN ?? 0)) of \(Fmt.int(sb?.sinceTarget ?? 20)) trades"
        case 2: return "\(Fmt.pct(sb?.allTimePct, digits: 0)) of money put in"
        default: return "\(Fmt.int(sb?.todayWon ?? 0)) won · \(Fmt.int(sb?.todayLost ?? 0)) lost today"
        }
    }
    private func seg(_ i: Int, _ t: String) -> some View {
        let on = window == i
        return Button { withAnimation(.snappy(duration: 0.2)) { window = i } } label: {
            Text(t).font(.system(size: 14, weight: on ? .medium : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(on ? Theme.text : Theme.sub)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(on ? Theme.card : .clear, in: Capsule())
                .shadow(color: .black.opacity(on ? 0.06 : 0), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Black pill action.
struct BlackPill: View {
    var title: String
    var icon: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.onSelected)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.selected, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// One strategy's real trades closed today (Pacific): count, dollars and one bar per trade (green up, rose down).
struct StrategyDay: Identifiable {
    var id: String
    var name: String
    var trades: Int
    var pnl: Double
    var bars: [Double]

    static func from(_ feed: Feed) -> [StrategyDay] {
        let today = feed.shownLiveTrades.filter { $0.status == "closed" && PacificDay.isToday($0.sellTs) && $0.pnl != nil }
        let groups = Dictionary(grouping: today) { $0.strategy ?? "other" }
        return groups.map { key, ts in
            let sorted = ts.sorted { ($0.sellTs ?? .distantPast) < ($1.sellTs ?? .distantPast) }
            return StrategyDay(id: key, name: prettyName(key, feed), trades: ts.count,
                               pnl: ts.compactMap { $0.pnl }.reduce(0, +), bars: Array(sorted.compactMap { $0.pnl }.suffix(12)))
        }
        .sorted { ($0.trades, $0.pnl) > ($1.trades, $1.pnl) }
    }

    static func prettyName(_ id: String, _ feed: Feed) -> String {
        let fromFeed = feed.strategyName(id)
        if fromFeed != id { return fromFeed }
        let words = id.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

struct StrategyCardsRow: View {
    var days: [StrategyDay]
    var mainStrategy: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Strategies today").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text).padding(.horizontal, 4)
            if days.isEmpty {
                Text("No real trades closed yet today.").font(.system(size: 14)).foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16).emberSurface()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) { ForEach(days) { card($0) } }
                }
                .scrollClipDisabled()
            }
        }
    }

    private func card(_ d: StrategyDay) -> some View {
        let up = d.pnl >= 0
        let peak = max(0.01, d.bars.map { abs($0) }.max() ?? 0.01)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(d.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                Text("\(d.trades) trade\(d.trades == 1 ? "" : "s")\(d.id == mainStrategy ? " · main" : "")")
                    .font(.system(size: 12)).foregroundStyle(Theme.sub)
                Text(Fmt.money(d.pnl)).font(.system(size: 26, weight: .light)).monospacedDigit()
                    .foregroundStyle(Theme.text).padding(.top, 8)
            }
            .padding(.horizontal, 16).padding(.top, 16)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(d.bars.enumerated()), id: \.offset) { _, v in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(v >= 0 ? Color(hex: 0x9ED7B7) : Color(hex: 0xEBA3B5))
                        .frame(height: max(4, 40 * abs(v) / peak))
                }
            }
            .frame(height: 40, alignment: .bottom)
            .padding(.horizontal, 16).padding(.top, 12)
            .accessibilityHidden(true)
            Text(up ? "▲ up today" : "▼ down today").font(.system(size: 12))
                .foregroundStyle(up ? Verdict.upText : Verdict.downText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(up ? Verdict.upFill : Verdict.downFill)
                .padding(.top, 12)
        }
        .frame(width: 168)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// "Is it working?" (teal header, white sheet): picking coins, selling, making money, paper challenger.
struct ResultsSheet: View {
    var feed: Feed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let sb = feed.scoreboard
        VStack(spacing: 0) {
            HStack {
                Text("Real money").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(height: 40).background(.white.opacity(0.12), in: Capsule())
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain).accessibilityLabel("Close")
            }
            .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 22)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Is it working?").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.text)
                        .padding(.horizontal, 8).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
                    row("Picking coins", "Wallet-follow buys that went up 50%+ within 90 min",
                        picking.tag, picking.tone, "\(Fmt.int(sb?.picksUp50 ?? 0)) of \(Fmt.int(sb?.picksN ?? 0))", picking.tone == .yes ? Verdict.upText : Theme.text)
                    row("Selling", "\(sb?.sinceLabel ?? "New rules")\(sb?.sinceTs.map { " since \(PacificDay.time($0))" } ?? "") · verdict at \(Fmt.int(sb?.sinceTarget ?? 20)) trades",
                        selling.tag, selling.tone, Fmt.money(sb?.sinceUsd), Theme.text)
                    row("Making money", "Wallet-follow, all \(Fmt.int(sb?.wfN ?? 0)) real trades",
                        (sb?.wfUsd ?? 0) > 0 ? "Yes" : "Not yet", (sb?.wfUsd ?? 0) > 0 ? .yes : .no, Fmt.money(sb?.wfUsd), Verdict.text(sb?.wfUsd))
                    if let p = feed.paper {
                        row("Paper challenger", "\(feed.strategyName(p.strategy)) at \(p.sizePct.map { Fmt.share($0 * 100) } ?? "8%") from \(Fmt.usd(p.bankroll)) · real today \(Fmt.money(p.livePnlSince))",
                            "Paper", .paper, Fmt.money(p.pnl), Theme.text)
                    }
                }
                .padding(.horizontal, 12).padding(.top, 22).padding(.bottom, 30)
            }
            .background(Theme.card)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
            .ignoresSafeArea(edges: .bottom)
        }
        .background(Theme.teal.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }

    private enum Tone { case yes, testing, no, paper }

    private var picking: (tag: String, tone: Tone) {
        guard let n = feed.scoreboard?.picksN, n > 0, let up = feed.scoreboard?.picksUp50 else { return ("Testing", .testing) }
        return up / n >= 0.5 ? ("Yes", .yes) : ("Not yet", .no)
    }
    private var selling: (tag: String, tone: Tone) {
        let sb = feed.scoreboard
        let n = sb?.sinceN ?? 0, target = sb?.sinceTarget ?? 20
        if n < target { return ("Testing", .testing) }
        return (sb?.sinceUsd ?? 0) > 0 ? ("Yes", .yes) : ("No", .no)
    }

    private func row(_ title: String, _ detail: String, _ tag: String, _ tone: Tone, _ value: String, _ valueColor: Color) -> some View {
        let fill: Color = tone == .yes ? Verdict.upFill : tone == .testing ? Verdict.warnFill : tone == .no ? Verdict.downFill : Theme.blueFill
        let fg: Color = tone == .yes ? Verdict.upText : tone == .testing ? Verdict.warnText : tone == .no ? Verdict.downText : Color(hex: 0x3F63B5)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text)
                    Text(detail).font(.system(size: 13)).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(tag).font(.system(size: 12, weight: .semibold)).foregroundStyle(fg)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            Text(value).font(.system(size: 26, weight: .semibold)).monospacedDigit().foregroundStyle(valueColor)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// One real trade: the result big, RETURNED when the stake came back, put in / came out / held.
struct TradeDetailSheet: View {
    var trade: ExecTrade
    var feed: Feed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let result = trade.isOpen ? trade.openPnl : trade.pnl
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain).accessibilityLabel("Close")
                Spacer()
                Text(trade.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.text)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 8).padding(.top, 12)
            VStack(spacing: 10) {
                Text("\(StrategyDay.prettyName(trade.strategy ?? "trade", feed)) · real money").font(.system(size: 14)).foregroundStyle(Theme.sub)
                Text(Fmt.money(result)).font(.system(size: 60, weight: .light)).tracking(-2).monospacedDigit()
                    .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.5)
                HStack(spacing: 6) {
                    if let pct = pct(result) {
                        Text("\(pct >= 0 ? "▲" : "▼") \(Fmt.pct(pct, digits: 0)) on \(Fmt.usd(trade.size))").font(.system(size: 13))
                            .foregroundStyle(pct >= 0 ? Verdict.upText : Verdict.downText)
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(pct >= 0 ? Verdict.upFill : Verdict.downFill, in: Capsule())
                    }
                    if trade.stakeBack {
                        Text("RETURNED").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.onSelected)
                            .padding(.horizontal, 12).padding(.vertical, 5).background(Theme.selected, in: Capsule())
                    }
                }
            }
            .padding(.top, 18)
            Spacer(minLength: 24)
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    tile("Put in", Fmt.usd(trade.size))
                    tile(trade.isOpen ? "Worth now" : "Came out", Fmt.usd(outValue))
                    tile("Held", held)
                }
                Text(story).font(.system(size: 13)).foregroundStyle(Theme.sub).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20).padding(.bottom, 10)
            .background(Theme.ground)
        }
        .background(Theme.card.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func pct(_ r: Double?) -> Double? {
        guard let r, let s = trade.size, s > 0 else { return nil }
        return r / s * 100
    }
    private var outValue: Double? {
        guard let s = trade.size else { return nil }
        if trade.isOpen { return (trade.heldUsd ?? s) + (trade.takenBackUsd ?? 0) }
        return trade.pnl.map { s + $0 }
    }
    private var held: String {
        guard let b = trade.buyTs else { return Fmt.dash }
        let end = trade.isOpen ? Date() : (trade.sellTs ?? Date())
        let m = max(0, Int(end.timeIntervalSince(b) / 60))
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m) min"
    }
    private var story: String {
        var s = trade.stakeBack ? "Sold two-thirds at +50%, so the money put in came back. " : ""
        if trade.isOpen { s += "Still open: the rest sells on the bot's exit rules." }
        else if let r = trade.exitReason { s += "Sold: \(r)." }
        return s
    }
    private func tile(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 19)).monospacedDigit().foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
