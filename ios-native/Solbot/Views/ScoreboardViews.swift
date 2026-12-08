import SwiftUI

/// Home's answer-first section (build 38, user Dec 7: "redesign the app so it's painfully obvious how much profit we're in"):
/// one big up/down number for today, three time windows, "Is it working?", open trades in dollars, and a bottom row.
/// Real money only; paper trading sits on its own tile so a paper win never looks like a real one.

enum Verdict {
    // light theme (build 40): pastel fills, deep text colours that pass 4.5:1 on them
    static let upText = Color(hex: 0x1F7A4D)
    static let downText = Color(hex: 0xB23A57)
    static let upFill = Color(hex: 0xDDF0E6)
    static let upStroke = Color(hex: 0xC4E4D2)
    static let downFill = Color(hex: 0xF8E1E8)
    static let downStroke = Color(hex: 0xEFC9D4)
    static let warnText = Color(hex: 0x8A5D0B)
    static let warnFill = Color(hex: 0xF6ECD3)

    static func text(_ v: Double?) -> Color {
        guard let v, abs(v) >= 0.005 else { return Theme.text }
        return v > 0 ? upText : downText
    }
}

enum PacificDay {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return c
    }
    static func isToday(_ d: Date?) -> Bool {
        guard let d else { return false }
        return calendar.isDate(d, inSameDayAs: Date())
    }
    static func time(_ d: Date?) -> String {
        guard let d else { return Fmt.dash }
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US")
        return f.string(from: d)
    }
}

/// "Today, if you sold everything now: −$4.91 down", the whole card tinted green or red.
struct VerdictCard: View {
    var sb: Scoreboard?
    var onTap: () -> Void

    var body: some View {
        let total = sb?.todayTotal
        let up = (total ?? 0) >= 0.005
        let down = (total ?? 0) <= -0.005
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Today, if you sold everything now").font(.subheadline).foregroundStyle(Theme.sub)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(Fmt.money(total))
                        .font(.system(size: 56, weight: .bold)).tracking(-1.6).monospacedDigit()
                        .foregroundStyle(Verdict.text(total))
                        .lineLimit(1).minimumScaleFactor(0.5)
                    if up || down {
                        Text(up ? "up" : "down").font(.system(size: 18, weight: .semibold)).foregroundStyle(Verdict.text(total))
                    }
                }
                Mono("Closed \(Fmt.money(sb?.todayClosed)) (\(Fmt.int(sb?.todayClosedN ?? 0)) trades) · open \(Fmt.money(sb?.openPnl ?? 0)) (\(Fmt.int(sb?.openN ?? 0)))",
                     color: Theme.sub, size: 12)
                    .fixedSize(horizontal: false, vertical: true)
                if let sb, (sb.todayClosedN ?? 0) > 0 {
                    FlowChips(items: chips(sb))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(up ? Verdict.upFill : down ? Verdict.downFill : Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(up ? Verdict.upStroke : down ? Verdict.downStroke : Theme.border, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens today's trades")
    }

    private func chips(_ sb: Scoreboard) -> [String] {
        var out = ["\(Fmt.int(sb.todayWon ?? 0)) won · \(Fmt.int(sb.todayLost ?? 0)) lost"]
        if let b = sb.bestUsd, b > 0, let s = sb.bestSymbol { out.append("Best \(Fmt.money(b)) \(s)") }
        if let w = sb.worstUsd, w < 0, let s = sb.worstSymbol { out.append("Worst \(Fmt.money(w)) \(s)") }
        return out
    }
}

/// Soft rounded chips that wrap onto a second line when they don't fit.
struct FlowChips: View {
    var items: [String]
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(items, id: \.self) { chip($0) } }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { ForEach(items.prefix(2), id: \.self) { chip($0) } }
                HStack(spacing: 8) { ForEach(items.dropFirst(2), id: \.self) { chip($0) } }
            }
            VStack(alignment: .leading, spacing: 8) { ForEach(items, id: \.self) { chip($0) } }
        }
    }
    private func chip(_ t: String) -> some View {
        Text(t).font(.system(size: 13)).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .foregroundStyle(Theme.text)
            .background(Color.black.opacity(0.05), in: Capsule())
    }
}

/// Today · since the last rule change · all time, side by side, so one good hour can't pass for a good week.
struct WindowsRow: View {
    var sb: Scoreboard?
    var body: some View {
        HStack(spacing: 8) {
            tile("Today", Fmt.money(sb?.todayTotal), tone: Verdict.text(sb?.todayTotal),
                 note: "\(Fmt.int((sb?.todayClosedN ?? 0) + (sb?.openN ?? 0))) trades")
            tile(sb?.sinceLabel ?? "Since change", Fmt.money(sb?.sinceUsd), tone: Verdict.text(sb?.sinceUsd),
                 note: sinceNote)
            tile("All time", Fmt.pct(sb?.allTimePct, digits: 0), tone: Verdict.text(sb?.allTimeUsd),
                 note: Fmt.money(sb?.allTimeUsd))
        }
    }

    private var sinceNote: String {
        let n = Fmt.int(sb?.sinceN ?? 0)
        if let t = sb?.sinceTarget, t > 0 { return "\(n) of \(Fmt.int(t)) trades" }
        return "\(n) trades"
    }

    private func tile(_ label: String, _ value: String, tone: Color, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.sub).lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(.system(size: 19, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(note).font(.system(size: 12)).foregroundStyle(Theme.sub).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface(radius: 16)
        .accessibilityElement(children: .combine)
    }
}

/// "Is it working?": picking coins / selling / making money, each with a plain verdict and the number behind it.
struct WorkingCard: View {
    var sb: Scoreboard?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Is it working?").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                .accessibilityAddTraits(.isHeader)
            row(picking.0, picking.1, "Picking coins", picking.2)
            row(selling.0, selling.1, "Selling", selling.2)
            row(money.0, money.1, "Making money", money.2)
        }
        .padding(.horizontal, 16).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface(radius: 20)
    }

    private enum Tone { case yes, testing, no }

    /// most wallet-follow buys reaching +50% within 90 min = the picks are good
    private var picking: (String, Tone, String) {
        guard let n = sb?.picksN, n > 0, let up = sb?.picksUp50 else { return ("Testing", .testing, "Not enough trades yet") }
        var line = "\(Fmt.int(up)) of \(Fmt.int(n)) wallet-follow buys went up 50%+ within 90 minutes"
        if let x = sb?.picksUp5x, x > 0 { line += ", \(Fmt.int(x)) went 5x+" }
        return up / n >= 0.5 ? ("Yes", .yes, line) : ("Not yet", .no, line)
    }

    /// the latest sell rules, judged once `target` trades have closed under them
    private var selling: (String, Tone, String) {
        let n = sb?.sinceN ?? 0, target = sb?.sinceTarget ?? 20, usd = sb?.sinceUsd ?? 0
        let since = sb?.sinceTs.map { " since \(PacificDay.time($0))" } ?? ""
        if n < target {
            return ("Testing", .testing, "New rules\(since): \(Fmt.money(usd)) over \(Fmt.int(n)) trades; verdict after \(Fmt.int(target))")
        }
        return usd > 0 ? ("Yes", .yes, "New rules\(since): \(Fmt.money(usd)) over \(Fmt.int(n)) trades")
                       : ("No", .no, "New rules\(since): \(Fmt.money(usd)) over \(Fmt.int(n)) trades")
    }

    private var money: (String, Tone, String) {
        let usd = sb?.wfUsd ?? 0, n = sb?.wfN ?? 0
        let line = "Wallet-follow \(Fmt.money(usd)) over \(Fmt.int(n)) real trades"
        return usd > 0 ? ("Yes", .yes, line) : ("Not yet", .no, line)
    }

    private func row(_ tag: String, _ tone: Tone, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(tag).font(.system(size: 12, weight: .semibold))
                .frame(minWidth: 64).padding(.vertical, 4).padding(.horizontal, 6)
                .foregroundStyle(tone == .yes ? Verdict.upText : tone == .testing ? Verdict.warnText : Verdict.downText)
                .background(tone == .yes ? Verdict.upFill : tone == .testing ? Verdict.warnFill : Verdict.downFill,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                Text(detail).font(.system(size: 13)).foregroundStyle(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Open real trades in dollars: in · back · left, the profit if sold now, and a "RETURNED" badge once the stake returned.
struct OpenNowCard: View {
    var trades: [ExecTrade]
    var onSeeAll: () -> Void
    var onTap: (ExecTrade) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Open now · \(trades.count)").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Button("All trades ›", action: onSeeAll).font(.footnote).foregroundStyle(Theme.sub).frame(minHeight: 44)
            }
            .padding(.horizontal, 4)
            if trades.isEmpty {
                Mono("Nothing open right now. The bot buys on the next signal.", size: 12)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16).emberSurface()
            }
            ForEach(trades) { t in Button { onTap(t) } label: { OpenDollarRow(trade: t) }.buttonStyle(.plain).accessibilityHint("Opens the trade") }
        }
    }
}

struct OpenDollarRow: View {
    var trade: ExecTrade
    var body: some View {
        let pnl = trade.openPnl
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(trade.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                if trade.stakeBack { Pill(text: "RETURNED", color: Verdict.upText) }
                Spacer()
                Text(Fmt.money(pnl)).font(.system(size: 22, weight: .bold)).monospacedDigit().foregroundStyle(Verdict.text(pnl))
            }
            HStack {
                Mono("in \(Fmt.usd(trade.size))", size: 12)
                Spacer()
                Mono("back \(Fmt.usd(trade.takenBackUsd ?? 0))", size: 12)
                Spacer()
                Mono("left \(Fmt.usd(trade.heldUsd))", size: 12)
            }
            if trade.buyTs != nil { HoldClock(trade: trade) }
            Mono(trade.stakeBack ? "Your money is returned: the rest is free money" : "Takes the stake back at +50%", size: 11)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Worth now · loss stop · paper (not real), at the bottom of Home.
struct BottomRow: View {
    var worth: Double?
    var sb: Scoreboard?
    var paperToday: Double?
    var onWorth: () -> Void
    var onPaper: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onWorth) {
                tile("Worth now ›", Fmt.usd(worth), tone: Theme.text, note: "cash out")
            }
            .buttonStyle(.plain)
            tile("Loss stop", sb?.lossStopOn == true ? Fmt.share((sb?.lossStopPct ?? 0.5) * 100) : "Off",
                 tone: Theme.text, note: sb?.lossStopOn == true ? "of money put in" : "\(Fmt.share((sb?.lossStopPct ?? 0.5) * 100)) when on")
            Button(action: onPaper) {
                tile("Paper ›", Fmt.money(paperToday), tone: Verdict.text(paperToday), note: "today, not real")
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(_ label: String, _ value: String, tone: Color, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.sub).lineLimit(1)
            Text(value).font(.system(size: 17, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(note).font(.system(size: 11)).foregroundStyle(Theme.sub).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
        .emberSurface(radius: 16)
        .contentShape(Rectangle())
    }
}

/// Activity's real-money summary for today: total, a won/lost bar, and the dollars on each side.
struct TodaySummaryCard: View {
    var sb: Scoreboard?
    var body: some View {
        let won = sb?.todayWon ?? 0, lost = sb?.todayLost ?? 0
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Fmt.int(sb?.todayClosedN ?? 0)) closed today").font(.subheadline).foregroundStyle(Theme.sub)
                Spacer()
                Text(Fmt.money(sb?.todayClosed)).font(.system(size: 26, weight: .bold)).monospacedDigit()
                    .foregroundStyle(Verdict.text(sb?.todayClosed))
            }
            if won + lost > 0 {
                GeometryReader { g in
                    HStack(spacing: 2) {
                        Rectangle().fill(Color.gain).frame(width: max(0, (g.size.width - 2) * CGFloat(won / (won + lost))))
                        Rectangle().fill(Verdict.downStroke)
                    }
                }
                .frame(height: 10)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .accessibilityHidden(true)
            }
            HStack {
                (Text("\(Fmt.int(won)) won").foregroundColor(Verdict.upText).bold() + Text(" · \(Fmt.money(sb?.todayWonUsd ?? 0))").foregroundColor(Theme.sub))
                Spacer()
                (Text("\(Fmt.int(lost)) lost").foregroundColor(Verdict.downText).bold() + Text(" · \(Fmt.money(sb?.todayLostUsd ?? 0))").foregroundColor(Theme.sub))
            }
            .font(.system(size: 13)).monospacedDigit()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface(radius: 20)
    }
}
