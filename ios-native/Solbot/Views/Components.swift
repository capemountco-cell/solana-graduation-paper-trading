import SwiftUI
import UIKit

/// White rounded card used for every section (bank-app style).
struct Card<Content: View>: View {
    var title: String?
    var subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }
}

/// Section heading with an optional trailing pill, e.g. "Practice account  [Fake money]".
struct SectionHeader: View {
    var title: String
    var pill: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.weight(.semibold))
            Spacer()
            if let pill { Pill(text: pill) }
        }
        .padding(.horizontal, 4)
    }
}

struct StatTile: View {
    var label: String
    var value: String
    var tone: Color = .primary
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.6)
            if let note {
                Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.chip, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct Pill: View {
    var text: String
    var color: Color = .secondary

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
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
            Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 11)
                .foregroundStyle(copied ? Color.gain : Color.white)
                .background(copied ? Color.gain.opacity(0.15) : Theme.brand, in: Capsule())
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
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(alignment: .center, spacing: 12) {
                Text(value ?? Fmt.dash)
                    .font(.body.weight(.semibold)).monospaced()
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CopyButton(value: value, label: label)
            }
            if let hint {
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// "● Updated 4s ago" — redraws itself every second without touching the rest of the screen.
/// Shown only when the connection has been down for over a minute (FeedStore.stale): when the numbers were last updated.
struct FreshnessPill: View {
    @EnvironmentObject private var store: FeedStore
    var onDark = false

    init(onDark: Bool = false) { self.onDark = onDark }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 6) {
                Circle().fill(dot).frame(width: 7, height: 7)
                Text(label(ctx.date)).font(.caption.weight(.medium)).monospacedDigit()
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .foregroundStyle(onDark ? Color.white.opacity(0.9) : Color.secondary)
            .background(onDark ? Color.white.opacity(0.12) : Theme.chip, in: Capsule())
        }
    }

    private var dot: Color {
        if store.error != nil || store.isFromCache { return .orange }
        return store.lastUpdated == nil ? .orange : Theme.mint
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
                Text(msg).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                Button("Try again") { Task { await store.refresh() } }
                    .font(.subheadline.weight(.semibold))
                    .disabled(store.isLoading)
            }
            .padding(12)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// Shared scaffold for the list tabs: grouped background, pull to refresh, banner, and a redacted
/// skeleton (grey bars in the real layout) during the very first load instead of a spinner.
struct Screen<Content: View>: View {
    var title: String
    @EnvironmentObject private var store: FeedStore
    private let content: (Feed) -> Content

    init(title: String, @ViewBuilder content: @escaping (Feed) -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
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
                .padding(.bottom, 24)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.ground.ignoresSafeArea())
            .refreshable { await store.userRefresh() }
            .navigationTitle(title)
            .toolbar {
                if store.stale { ToolbarItem(placement: .topBarTrailing) { FreshnessPill() } }
            }
        }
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
