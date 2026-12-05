import SwiftUI
import UIKit

/// Ember card: charcoal surface, 1px hairline border, 18pt corners, no shadow.
struct Card<Content: View>: View {
    var title: String?
    var subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline).foregroundStyle(Theme.sub)
                    if let subtitle {
                        Text(subtitle).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.muted)
                    }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface()
    }
}

extension View {
    /// the charcoal card surface with its hairline border
    func emberSurface(radius: CGFloat = 18, fill: Color = Theme.card, stroke: Color = Theme.border) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(stroke, lineWidth: 1))
    }
}

/// Small monospaced caption used for every secondary figure ("avg per trade · 55 trades").
struct Mono: View {
    var text: String
    var color: Color = Theme.muted
    var size: CGFloat = 11
    init(_ text: String, color: Color = Theme.muted, size: CGFloat = 11) { self.text = text; self.color = color; self.size = size }
    var body: some View {
        Text(text).font(.system(size: size, design: .monospaced)).foregroundStyle(color).monospacedDigit()
    }
}

/// Page header from the Ember layout: breadcrumb row (icon · page · right accessory), then a big title
/// whose second half is grey ("Friday Dec 5", "Trades today").
struct EmberHeader<Trailing: View>: View {
    var icon: String
    var crumb: String
    var title: String
    var grey: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 13, weight: .medium))
                Text(crumb).font(.subheadline)
                Spacer()
                trailing
            }
            .foregroundStyle(Theme.muted)
            .frame(minHeight: 28)
            (Text(title).foregroundColor(Theme.text) + Text(grey.map { " " + $0 } ?? "").foregroundColor(Theme.faint))
                .font(.system(size: 40, weight: .medium))
                .tracking(-1.2)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension EmberHeader where Trailing == EmptyView {
    init(icon: String, crumb: String, title: String, grey: String?) {
        self.init(icon: icon, crumb: crumb, title: title, grey: grey) { EmptyView() }
    }
}

/// "● Live · 11 AM–12 AM" style status: coloured dot plus mono label.
struct DotLabel: View {
    var text: String
    var color: Color
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Mono(text, color: color, size: 12)
        }
    }
}

/// Section heading in the Ember list style: small mono label left, optional mono label right.
struct SectionHeader: View {
    var title: String
    var pill: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Mono(title, size: 12)
            Spacer()
            if let pill { Mono(pill, size: 12) }
        }
        .padding(.horizontal, 4)
    }
}

struct StatTile: View {
    var label: String
    var value: String
    var tone: Color = Theme.text
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 22, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.6)
            if let note { Mono(note).lineLimit(2) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface(radius: 14, fill: Theme.chip, stroke: Theme.borderHi)
    }
}

/// Big Ember stat card: label, large figure, mono note ("Open trades 00 · up to …").
struct BigStat: View {
    var label: String
    var value: String
    var tone: Color = Theme.text
    var note: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 30, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.5)
            if let note { Mono(note).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface(radius: 16)
    }
}

/// Solid mono tag ("NEW", "LIVE 5%") or a soft pill.
struct Pill: View {
    var text: String
    var color: Color = Theme.muted
    var solid = false

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .foregroundStyle(solid ? Theme.ground : color)
            .background(solid ? color : color.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Rounded filter chip (Real / Paper / Open).
struct Chip: View {
    var text: String
    var on: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 14).frame(height: 36)
                .foregroundStyle(on ? Color(hex: 0xF3F2EF) : Theme.sub)
                .background(on ? Theme.selected : Theme.card, in: Capsule())
                .overlay(Capsule().stroke(on ? Color(hex: 0x3A3A3D) : Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Square 44pt icon button from the Ember header (search, Lab).
struct IconButton: View {
    var icon: String
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.sub)
                .frame(width: 44, height: 44)
                .emberSurface(radius: 12, fill: Color(hex: 0x151516))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The glowing strategy curves: one hump per strategy whose height is its average result per trade.
/// Winners rise above the baseline in their own colour with a soft glow; losers dip below it in grey.
struct GlowCurves: View {
    struct Item: Identifiable { var id: String; var value: Double; var color: Color }
    var items: [Item]
    var height: CGFloat = 150

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let base = h * 0.55
            let top = max(1, items.map { $0.value }.filter { $0 > 0 }.max() ?? 1)
            let bottom = max(1, items.map { -$0.value }.filter { $0 > 0 }.max() ?? 1)
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Path { p in let y = h * CGFloat(i) / 4; p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: w, y: y)) }
                        .stroke(Theme.border, lineWidth: 1)
                }
                ForEach(items.filter { $0.value < 0 }) { it in
                    hump(w: w, base: base, peak: base + (h - base - 6) * CGFloat(-it.value / bottom), start: 0.18)
                        .stroke(Color(hex: 0x5C5B58), lineWidth: 1.4)
                }
                ForEach(items.filter { $0.value >= 0 }.sorted { $0.value < $1.value }) { it in
                    hump(w: w, base: base, peak: base - (base - 6) * CGFloat(it.value / top), start: 0.03)
                        .stroke(it.color, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                        .shadow(color: it.color.opacity(0.6), radius: 6)
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(items.map { "\($0.id) \(Fmt.pct($0.value, digits: 0))" }.joined(separator: ", "))
    }

    private func hump(w: CGFloat, base: CGFloat, peak: CGFloat, start: CGFloat) -> Path {
        Path { p in
            let x0 = w * start, x1 = w * 0.97, mid = (x0 + x1) / 2, span = x1 - x0
            p.move(to: CGPoint(x: x0, y: base))
            p.addCurve(to: CGPoint(x: mid, y: peak), control1: CGPoint(x: x0 + span * 0.25, y: base), control2: CGPoint(x: mid - span * 0.2, y: peak))
            p.addCurve(to: CGPoint(x: x1, y: base), control1: CGPoint(x: mid + span * 0.2, y: peak), control2: CGPoint(x: x1 - span * 0.25, y: base))
        }
    }
}

/// Copies to the clipboard with a haptic tap and a brief "Copied" state.
struct CopyButton: View {
    var value: String?
    var label: String
    @State private var copied = false

    init(value: String?, label: String) {
        self.value = value
        self.label = label
    }

    var body: some View {
        Button {
            guard let value else { return }
            UIPasteboard.general.string = value
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation { copied = true }
            Task {
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                withAnimation { copied = false }
            }
        } label: {
            Text(copied ? "Copied" : "Copy")
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 14).frame(height: 44)
                .foregroundStyle(copied ? Color.gain : Color(hex: 0xF3F2EF))
                .emberSurface(radius: 12, fill: Theme.selected, stroke: Color(hex: 0x3A3A3D))
        }
        .buttonStyle(.plain)
        .disabled(value == nil)
        .opacity(value == nil ? 0.4 : 1)
        .accessibilityLabel("Copy \(label)")
    }
}

struct CopyRow: View {
    var label: String
    var value: String?
    var hint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline).foregroundStyle(Theme.sub)
            HStack(alignment: .center, spacing: 8) {
                Text(value ?? Fmt.dash)
                    .font(.system(size: 13, design: .monospaced)).foregroundStyle(Theme.text)
                    .lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .emberSurface(radius: 12, fill: Color(hex: 0x0F0F10), stroke: Theme.borderHi)
                CopyButton(value: value, label: label)
            }
            if let hint { Mono(hint).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .emberSurface()
    }
}

/// "● Updated 4s ago" — redraws itself every second without touching the rest of the screen.
/// Shown only when the connection has been down for over a minute (FeedStore.stale): when the numbers were last updated.
struct FreshnessPill: View {
    @EnvironmentObject private var store: FeedStore
    var onDark = true

    init(onDark: Bool = true) { self.onDark = onDark }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            DotLabel(text: label(ctx.date), color: dot)
        }
    }

    private var dot: Color {
        if store.error != nil || store.isFromCache { return .orange }
        return store.lastUpdated == nil ? .orange : Theme.accent
    }

    private func label(_ now: Date) -> String {
        guard let t = store.lastUpdated else { return "Connecting…" }
        if store.error != nil || store.isFromCache { return "Last update \(Fmt.ago(t, now: now))" }
        return "Updated \(Fmt.ago(t, now: now))"
    }
}

/// Offline / first-load message with a Try again button — never an endless spinner.
struct StatusBanner: View {
    @EnvironmentObject private var store: FeedStore

    init() {}

    var body: some View {
        if store.stale, let msg = store.error {
            HStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark").foregroundStyle(.orange)
                Text(msg).font(.subheadline).foregroundStyle(Theme.text).frame(maxWidth: .infinity, alignment: .leading)
                Button("Try again") { Task { await store.refresh() } }
                    .font(.subheadline.weight(.semibold))
                    .disabled(store.isLoading)
            }
            .padding(12)
            .emberSurface(radius: 14, fill: Color.orange.opacity(0.1), stroke: Color.orange.opacity(0.3))
        }
    }
}

/// Space the floating bottom nav covers, so the last card can scroll clear of it.
let navClearance: CGFloat = 104

/// Shared Ember page: near-black ground, header (breadcrumb + big title), pull to refresh, banner, and a redacted
/// skeleton (grey bars in the real layout) during the very first load instead of a spinner.
struct Screen<Header: View, Content: View>: View {
    @EnvironmentObject private var store: FeedStore
    private let header: Header
    private let content: (Feed) -> Content

    init(@ViewBuilder header: () -> Header, @ViewBuilder content: @escaping (Feed) -> Content) {
        self.header = header()
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                StatusBanner()
                if let feed = store.feed {
                    content(feed)
                } else {
                    content(.placeholder)
                        .redacted(reason: .placeholder)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, navClearance)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .refreshable { await store.userRefresh() }
    }
}

// MARK: - Rug risk score

/// Plain-English names for the 8 rug warning signs the bot scores at every signal.
enum RiskFlag {
    static let all: [(id: String, title: String, detail: String)] = [
        ("tiny_trades", "Lots of tiny trades", "Average trade under $27: usually bots faking activity."),
        ("thin_volume", "Thin volume", "5-minute volume below 1.2x the pool's liquidity."),
        ("whale", "Whale holder", "One wallet holds more than 4.35% of the coin."),
        ("copycat", "Copycat name", "Another coin with the same name launched in the last 24 hours."),
        ("rugcheck", "RugCheck warning", "RugCheck's risk score is above its minimum."),
        ("few_holders", "Few holders", "Fewer than 282 holders."),
        ("off_high", "Off its high", "Already 10%+ below its high since launch."),
        ("few_sellers", "Few sellers", "Fewer than 321 sells in 5 minutes (selling may be blocked)."),
    ]
    static func title(_ id: String) -> String { all.first { $0.id == id }?.title ?? id }
    static func color(_ score: Int, skipAt: Int = 6) -> Color {
        if score >= skipAt { return .loss }
        if score >= 3 { return .orange }
        return .gain
    }
}

/// "Risk 2/8" pill; tap to see which warning signs the coin showed.
struct RiskBadge: View {
    var score: Int?
    var flags: [String]
    @State private var showing = false

    init(score: Int?, flags: [String]) {
        self.score = score
        self.flags = flags
    }

    var body: some View {
        if let score {
            Button { showing = true } label: {
                Text("Risk \(score)/8")
                    .font(.caption2.weight(.bold)).monospacedDigit()
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .foregroundStyle(RiskFlag.color(score))
                    .background(RiskFlag.color(score).opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rug risk \(score) of 8")
            .popover(isPresented: $showing) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rug risk \(score) of 8").font(.headline)
                    if flags.isEmpty {
                        Text("No warning signs at the time of the signal.").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(flags, id: \.self) { f in
                            Label(RiskFlag.title(f), systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline).foregroundStyle(.primary)
                        }
                    }
                    Text("The bot skips real-money buys at 6 or more.").font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(minWidth: 240, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
        }
    }
}

/// How the rug risk score has worked so far: rugs and average result per score, and what gets skipped.
struct RiskScoreCard: View {
    var buckets: [RiskBucket]
    var skipAt: Int

    var body: some View {
        Card(title: "Rug risk score", subtitle: "8 warning signs checked on every signal. Real money skips \(skipAt)+.") {
            if buckets.isEmpty {
                Text("No scored trades yet.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("Score").frame(width: 56, alignment: .leading)
                        Text("Trades").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("Rugged").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("Avg result").frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    .padding(.bottom, 6)
                    ForEach(buckets) { b in
                        HStack {
                            Text("\(b.score)/8").font(.subheadline.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(RiskFlag.color(b.score, skipAt: skipAt))
                                .frame(width: 56, alignment: .leading)
                            Text(Fmt.int(b.trades)).frame(maxWidth: .infinity, alignment: .trailing)
                            Text(Fmt.share(b.rugPct)).frame(maxWidth: .infinity, alignment: .trailing)
                            Text(Fmt.pct(b.avgPct, digits: 0)).foregroundStyle(Color.tone(b.avgPct))
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.subheadline).monospacedDigit()
                        .padding(.vertical, 5)
                        .opacity(b.score >= skipAt ? 0.6 : 1)
                    }
                }
            }
            DisclosureGroup("What the 8 signs are") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(RiskFlag.all, id: \.id) { f in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(f.title).font(.subheadline.weight(.semibold))
                            Text(f.detail).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.top, 6)
            }
            .font(.subheadline.weight(.semibold))
            Text("Benchmark strategy trades. Rugs count as a total loss in the average.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Time limit test

/// Is the 60-minute time limit right? Past trades replayed with other limits, plus where prices went after our sells.
struct TimeLimitCard: View {
    var rows: [HoldRow]
    var current: Int
    var after: AfterSummary?

    private var best: Int? {
        // best = beats the current limit in BOTH halves and has the highest average
        let cur = rows.first { $0.minutes == current }
        return rows.filter { r in
            guard let c = cur, r.minutes != current else { return false }
            return (r.firstHalfPct ?? -.infinity) > (c.firstHalfPct ?? .infinity) && (r.secondHalfPct ?? -.infinity) > (c.secondHalfPct ?? .infinity)
        }.max { ($0.avgPct ?? -.infinity) < ($1.avgPct ?? -.infinity) }?.minutes
    }

    var body: some View {
        Card(title: "Time limit test", subtitle: "Past trades replayed with other time limits. Now: \(current) min.") {
            if rows.isEmpty {
                Text("Not enough history yet.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("Limit").frame(width: 64, alignment: .leading)
                        Text("Avg").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("Older half").frame(maxWidth: .infinity, alignment: .trailing)
                        Text("Newer half").frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.bottom, 6)
                    ForEach(rows) { r in
                        HStack {
                            HStack(spacing: 4) {
                                Text(label(r.minutes)).font(.subheadline.weight(r.minutes == current || r.minutes == best ? .bold : .regular))
                                if r.minutes == current { Text("now").font(.caption2.weight(.bold)).foregroundStyle(.secondary) }
                                if r.minutes == best { Image(systemName: "star.fill").font(.caption2).foregroundStyle(Color.gain) }
                            }
                            .frame(width: 64, alignment: .leading)
                            pct(r.avgPct).frame(maxWidth: .infinity, alignment: .trailing)
                            pct(r.firstHalfPct).frame(maxWidth: .infinity, alignment: .trailing)
                            pct(r.secondHalfPct).frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.subheadline).monospacedDigit().padding(.vertical, 5)
                    }
                }
                if let b = best {
                    Text("\(label(b)) beat \(current) min in both halves. It is running as a paper strategy and replaces the current limit only if it also wins on 30+ live trades.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if let a = after, let n = a.trades, n > 0 {
                Divider()
                Text("After our sells").font(.subheadline.weight(.semibold))
                Text("\(Fmt.int(a.lower1h)) of \(Fmt.int(n)) coins were lower an hour after the bot sold (average \(Fmt.pct(a.avg1hPct, digits: 0))). \(Fmt.int(a.ran50)) ran 50%+ higher at some point first.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Average result per trade after ~3% costs; a rug counts as a total loss.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func label(_ m: Int) -> String { m < 60 || m % 60 != 0 ? "\(m) min" : "\(m / 60) h" }
    private func pct(_ v: Double?) -> some View { Text(Fmt.pct(v, digits: 0)).foregroundStyle(Color.tone(v)) }
}
