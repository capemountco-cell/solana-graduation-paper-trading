import SwiftUI
import UIKit

/// Lab (Ember layout): "Strategies vs live", the live strategy's card with the glowing curves, then every paper test
/// as a coloured-dot row with how far ahead of / behind live it is per trade. Tap a row for details and Go live.
struct StrategiesView: View {
    @State private var showAll = false

    init() {}

    var body: some View {
        Screen {
            EmberHeader(icon: "square.3.layers.3d", crumb: "Lab", title: "Strategies", grey: "vs live") {
                EmptyView()
            }
        } content: { feed in
            let live = feed.lab.first { $0.isLive }
            let tests = feed.lab.filter { !$0.isLive }
                .sorted { ($0.avgPct ?? -.infinity) > ($1.avgPct ?? -.infinity) }
            LiveStrategyCard(live: live, lab: feed.lab, note: live.flatMap { feed.labNotes[$0.id] })
            HStack {
                Mono("Paper tests · \(tests.count)", size: 12)
                Spacer()
                Mono("vs live · trades", size: 12)
            }
            .padding(.horizontal, 4)
            VStack(spacing: 2) {
                ForEach(tests) { s in
                    LabCard(strategy: s, live: live, note: feed.labNotes[s.id])
                }
            }
            if let overall = feed.labOverall {
                Card { Text(overall).font(.footnote).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true) }
            }
            FoldSection(title: "How the bot learns", key: "lab.fold.learn") { HowItLearnsCard() }
            FoldSection(title: "Rug risk score", key: "lab.fold.risk") { RiskScoreCard(buckets: feed.risk, skipAt: feed.riskSkipAt) }
            FoldSection(title: "Time limit test", key: "lab.fold.time") {
                TimeLimitCard(rows: feed.holdTest, current: feed.holdCurrentMin, after: feed.after)
            }
            FoldSection(title: "Older research strategies", key: "lab.fold.older") {
                VStack(spacing: 12) {
                    let running = feed.strategies.filter { $0.active }
                    let shown = showAll ? feed.strategies : running
                    Picker("Show", selection: $showAll) {
                        Text("Running (\(running.count))").tag(false)
                        Text("All (\(feed.strategies.count))").tag(true)
                    }
                    .pickerStyle(.segmented)
                    ForEach(shown.sorted { ($0.totalPnl ?? -.infinity) > ($1.totalPnl ?? -.infinity) }) { s in
                        StrategyCard(strategy: s, mirrored: s.id == feed.paper?.strategy)
                    }
                    Mono("Paper results per $10 trade since launch. The 90% range shows how sure we can be.")
                }
            }
        }
    }
}

/// The live strategy: avg per trade, both halves, win rate, and the curves of every strategy behind it.
private struct LiveStrategyCard: View {
    var live: LabStrategy?
    var lab: [LabStrategy]
    var note: String?

    var body: some View {
        let items = Array(lab.filter { $0.avgPct != nil }
            .sorted { ($0.avgPct ?? 0) > ($1.avgPct ?? 0) }.prefix(8))
            .map { GlowCurves.Item(id: $0.name, value: $0.avgPct ?? 0, color: StrategyColor.of($0.id)) }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(StrategyColor.of(live?.id ?? "")).frame(width: 8, height: 8)
                Text("Live · \(live?.name ?? "—")").font(.subheadline).foregroundStyle(Theme.sub).lineLimit(1)
                Spacer()
                Pill(text: "REAL MONEY", color: Color.gain)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(Fmt.pct(live?.avgPct, digits: 0)).font(.system(size: 34, weight: .semibold)).tracking(-0.6)
                    .monospacedDigit().foregroundStyle(Theme.text)
                Mono("avg / trade · \(Fmt.int(live?.trades)) trades", size: 12)
            }
            .padding(.top, 6)
            (Text("older half ").foregroundColor(Theme.muted)
             + Text(Fmt.pct(live?.firstHalfPct, digits: 0)).foregroundColor(Color.tone(live?.firstHalfPct))
             + Text(" · newer half ").foregroundColor(Theme.muted)
             + Text(Fmt.pct(live?.secondHalfPct, digits: 0)).foregroundColor(Color.tone(live?.secondHalfPct))
             + Text(" · won \(Fmt.share(live?.winPct))").foregroundColor(Theme.muted))
                .font(.system(size: 11, design: .monospaced)).monospacedDigit().padding(.top, 4)
            if !items.isEmpty {
                GlowCurves(items: items, height: 104).padding(.top, 10)
                LegendDots(items: Array(items.prefix(6))).padding(.top, 8)
            }
            if let note {
                Text(note).font(.footnote).foregroundStyle(Theme.sub).padding(.top, 10).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .emberSurface()
    }
}

/// A Lab card that folds to a one-line row; open/closed is remembered on this phone.
private struct FoldSection<Content: View>: View {
    var title: String
    @AppStorage private var open: Bool
    @ViewBuilder var content: Content

    init(title: String, key: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self._open = AppStorage(wrappedValue: false, key)
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 6) {
            Button { withAnimation(.snappy) { open.toggle() } } label: {
                HStack {
                    Text(title).font(.subheadline).foregroundStyle(open ? Theme.muted : Theme.text)
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(open ? EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4) : EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(open ? Color.clear : Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(open ? Color.clear : Theme.border, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open { content }
        }
    }
}

private struct StrategyCard: View {
    var strategy: Strategy
    var mirrored: Bool

    var body: some View {
        Card {
            HStack(alignment: .top) {
                Circle().fill(StrategyColor.of(strategy.id)).frame(width: 10, height: 10).padding(.top, 5)
                VStack(alignment: .leading, spacing: 2) {
                    Text(strategy.name).font(.headline).foregroundStyle(Theme.text)
                    if let d = strategy.desc { Text(d).font(.caption).foregroundStyle(.secondary).lineLimit(3) }
                }
                Spacer()
                if mirrored { Pill(text: "PAPER ACCOUNT", color: Color.gain) }
                else if !strategy.active { Pill(text: "PAUSED") }
            }
            HStack(spacing: 8) {
                StatTile(label: "Total", value: Fmt.money(strategy.totalPnl), tone: .tone(strategy.totalPnl))
                StatTile(label: "Trades", value: Fmt.int(strategy.trades))
                StatTile(label: "Win rate", value: Fmt.share(strategy.winRate))
            }
            HStack {
                (Text("Avg ") + Text(Fmt.money(strategy.avgPnl)).foregroundColor(Color.tone(strategy.avgPnl)).fontWeight(.semibold) + Text(" a trade"))
                Spacer()
                Text("90% range \(Fmt.money(strategy.ciLow)) to \(Fmt.money(strategy.ciHigh))")
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}

/// How the bot learns, in plain words.
private struct HowItLearnsCard: View {
    var body: some View {
        Card(title: "How the bot learns") {
            VStack(alignment: .leading, spacing: 6) {
                Label("Every 5 seconds: every new coin is checked against the current rules (rug score, don't-chase, entry and exit).", systemImage: "bolt.fill")
                Label("Every hour: each strategy and filter is re-measured. A rule only changes if the change wins in both the older and the newer half of the data.", systemImage: "arrow.triangle.2.circlepath")
                Label("New ideas run here on paper first. Tap Go live on one to ask Claude to switch real money to it.", systemImage: "flask")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// One running strategy: results, readiness against the live one, and a one-tap "Go live" request.
private struct LabCard: View {
    var strategy: LabStrategy
    var live: LabStrategy?
    var note: String?
    @State private var copied = false
    @State private var expanded: Bool
    /// strategy id -> when the go-live request was sent (kept on this phone, so the button stays green)
    @AppStorage("lab.requested") private var requestedRaw = "{}"

    private var requestedAt: Date? {
        guard let d = try? JSONDecoder().decode([String: Double].self, from: Data(requestedRaw.utf8)), let t = d[strategy.id] else { return nil }
        return Date(timeIntervalSince1970: t)
    }
    private func markRequested() {
        var d = (try? JSONDecoder().decode([String: Double].self, from: Data(requestedRaw.utf8))) ?? [:]
        d[strategy.id] = Date().timeIntervalSince1970
        if let data = try? JSONEncoder().encode(d), let str = String(data: data, encoding: .utf8) { requestedRaw = str }
    }

    private static let minTrades = 30

    init(strategy: LabStrategy, live: LabStrategy?, note: String?) {
        self.strategy = strategy; self.live = live; self.note = note
        _expanded = State(initialValue: false) // rows start folded
    }

    /// nil = ready; otherwise what is still missing
    private var missing: [String] {
        if strategy.isLive { return [] }
        var m: [String] = []
        let n = Int(strategy.trades ?? 0)
        if n < Self.minTrades { m.append("needs \(Self.minTrades) trades (\(n) so far)") }
        if let l = live {
            if (strategy.firstHalfPct ?? -.infinity) <= (l.firstHalfPct ?? .infinity) { m.append("behind live in the older half") }
            if (strategy.secondHalfPct ?? -.infinity) <= (l.secondHalfPct ?? .infinity) { m.append("behind live in the newer half") }
        }
        return m
    }

    var body: some View {
        let d = vsLive(strategy.avgPct, live?.avgPct)
        VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack(spacing: 12) {
                    Circle().fill(StrategyColor.of(strategy.id)).frame(width: 9, height: 9)
                    HStack(spacing: 6) {
                        Text(strategy.name).font(.system(size: 15)).foregroundStyle(Theme.text)
                            .lineLimit(1).truncationMode(.tail)
                        if missing.isEmpty { Pill(text: "READY", color: Color.gain) }
                        if requestedAt != nil { Pill(text: "ASKED", color: Color.gain) }
                    }
                    Spacer(minLength: 6)
                    // ahead of live is green, behind is coral
                    Mono(Fmt.pct(d ?? strategy.avgPct, digits: 0), color: Color.tone(d ?? strategy.avgPct), size: 12)
                        .frame(width: 56, alignment: .trailing)
                    Mono(Fmt.int(strategy.trades), size: 12).frame(width: 32, alignment: .trailing)
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(expanded ? "Collapse" : "Show details")
            if expanded {
                if let desc = strategy.desc {
                    Text(desc).font(.footnote).foregroundStyle(Theme.sub).fixedSize(horizontal: false, vertical: true)
                }
                details
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, expanded ? 14 : 0)
        .background(expanded ? Theme.chip : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(expanded ? Theme.borderHi : Color.clear, lineWidth: 1))
    }

    /// percentage points ahead of (+) or behind (-) the live strategy; nil for the live strategy itself or missing data
    private func vsLive(_ mine: Double?, _ theirs: Double?) -> Double? {
        guard !strategy.isLive, let mine, let theirs, live != nil else { return nil }
        return mine - theirs
    }

    @ViewBuilder
    private var details: some View {
            HStack(spacing: 8) {
                if let d = vsLive(strategy.avgPct, live?.avgPct) {
                    // paper test: how much better (or worse) per trade than what real money trades now
                    StatTile(label: "vs live", value: Fmt.pct(d, digits: 0), tone: .tone(d),
                             note: "\(Fmt.pct(strategy.avgPct, digits: 0)) vs \(Fmt.pct(live?.avgPct, digits: 0)) a trade")
                } else {
                    StatTile(label: "Avg per trade", value: Fmt.pct(strategy.avgPct, digits: 0), tone: .tone(strategy.avgPct))
                }
                StatTile(label: "Trades", value: Fmt.int(strategy.trades), note: strategy.openNow.map { $0 > 0 ? "\(Fmt.int($0)) open" : nil } ?? nil)
                StatTile(label: "Rugs", value: Fmt.int(strategy.rugs), tone: (strategy.rugs ?? 0) > 0 ? .loss : .primary)
            }
            HStack {
                Text("Older half \(Fmt.pct(strategy.firstHalfPct, digits: 0))")
                Spacer()
                Text("Newer half \(Fmt.pct(strategy.secondHalfPct, digits: 0))")
                Spacer()
                Text("Won \(Fmt.share(strategy.winPct))")
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            if let d1 = vsLive(strategy.firstHalfPct, live?.firstHalfPct), let d2 = vsLive(strategy.secondHalfPct, live?.secondHalfPct) {
                // winning = ahead of live in BOTH halves (the rule for going live)
                (Text("vs live: older ").foregroundColor(.secondary)
                 + Text(Fmt.pct(d1, digits: 0)).foregroundColor(Color.tone(d1)).fontWeight(.semibold)
                 + Text(" · newer ").foregroundColor(.secondary)
                 + Text(Fmt.pct(d2, digits: 0)).foregroundColor(Color.tone(d2)).fontWeight(.semibold)
                 + Text(d1 > 0 && d2 > 0 ? " · beating live" : " · not beating live").foregroundColor(d1 > 0 && d2 > 0 ? Color.gain : Color.secondary))
                    .font(.caption).monospacedDigit()
            }
            if let note {
                Label(note, systemImage: "text.bubble").font(.caption).foregroundStyle(.primary)
            }
            if !strategy.isLive {
                if !missing.isEmpty {
                    Text("Not proven yet: " + missing.joined(separator: ", ") + ".")
                        .font(.caption).foregroundStyle(.orange)
                }
                Button {
                    UIPasteboard.general.string = prompt
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    withAnimation { copied = true; markRequested() }
                    if let url = URL(string: "claude://") { UIApplication.shared.open(url) }
                    Task { try? await Task.sleep(nanoseconds: 2_500_000_000); withAnimation { copied = false } }
                } label: {
                    Label(copied ? "Copied. Paste it to Claude"
                          : requestedAt.map { "Asked Claude · \(Fmt.clock($0))" } ?? (missing.isEmpty ? "Go live" : "Ask Claude to go live"),
                          systemImage: copied || requestedAt != nil ? "checkmark.circle.fill" : "paperplane.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(copied || requestedAt != nil || missing.isEmpty ? Theme.text : Theme.onSelected)
                        .background(copied || requestedAt != nil ? Color.gain.opacity(0.25) : (missing.isEmpty ? StrategyColor.green.opacity(0.3) : Theme.selected), in: Capsule())
                }
                .buttonStyle(.plain)
                if requestedAt != nil && !copied {
                    Text("Request sent. Tap again to copy it once more.").font(.caption2).foregroundStyle(.secondary)
                }
            }
    }

    /// The message the user pastes to Claude. Contains the numbers so Claude can double-check before switching.
    private var prompt: String {
        var p = "Solbot: switch REAL MONEY to the strategy \"\(strategy.name)\" (\(strategy.id)). "
        p += "Lab numbers when I tapped: \(Fmt.int(strategy.trades)) trades, avg \(Fmt.pct(strategy.avgPct, digits: 0)) per trade "
        p += "(older half \(Fmt.pct(strategy.firstHalfPct, digits: 0)), newer half \(Fmt.pct(strategy.secondHalfPct, digits: 0))), \(Fmt.int(strategy.rugs)) rugs. "
        if let l = live {
            p += "Live now: \"\(l.name)\" (\(l.id)), \(Fmt.int(l.trades)) trades, avg \(Fmt.pct(l.avgPct, digits: 0)). "
        }
        p += missing.isEmpty ? "The app says it's ready. " : "The app says it's not proven yet (\(missing.joined(separator: ", "))); tell me the risk before switching. "
        p += "Keep every current limit (trade size, open trades that scale with the balance, 53% loss stop, 15% per-trade cap, 90-minute limit, rug-score and don't-chase skips)."
        return p
    }
}

/// Progress ring toward the 30 trades a strategy needs before it can be judged: "4" inside, "of 30" under it.
/// Fills blue as trades come in and turns green once the goal is reached.
struct TradesRing: View {
    var trades: Int
    var goal: Int

    private var progress: Double { min(1, Double(trades) / Double(max(goal, 1))) }
    private var done: Bool { trades >= goal }
    private static let blue = Color(red: 0.49, green: 0.71, blue: 1.0)

    var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.18), lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(done ? Color.gain : Self.blue, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
            VStack(spacing: 0) {
                Text("\(trades)").font(.system(size: 19, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(done ? "done" : "of \(goal)").font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
            }
        }
        .frame(width: 58, height: 58)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(trades) of \(goal) trades")
    }
}
