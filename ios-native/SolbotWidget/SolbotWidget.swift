import Foundation
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct SolbotEntry: TimelineEntry {
    var date: Date
    /// nil = nothing loaded yet (first fetch failed and no earlier copy)
    var snap: SolbotSnapshot?
    /// true when the fetch failed and this is the last good copy
    var offline = false
}

/// Fetches the feed itself every 15 minutes (no App Group on a sideloaded build) and keeps the last good numbers in the
/// extension's own defaults, so a failed fetch shows them instead of a blank widget.
struct SolbotProvider: TimelineProvider {
    private static let savedKey = "widget.snapshot.v1"
    static let refresh: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> SolbotEntry {
        SolbotEntry(date: Date(), snap: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SolbotEntry) -> Void) {
        if context.isPreview {
            completion(SolbotEntry(date: Date(), snap: Self.saved() ?? .sample))
            return
        }
        Task { completion(await Self.load()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SolbotEntry>) -> Void) {
        Task {
            let entry = await Self.load()
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(Self.refresh))))
        }
    }

    static func load() async -> SolbotEntry {
        do {
            var req = URLRequest(url: SolbotAPI.feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            var snap = SolbotSnapshot(feed: try FeedParse.feed(from: data))
            // a feed that briefly has no wallet value (e.g. the bot couldn't read the wallet) keeps the last known worth
            if snap.worth == nil, let prev = saved()?.worth { snap.worth = prev }
            if let enc = try? JSONEncoder().encode(snap) { UserDefaults.standard.set(enc, forKey: savedKey) }
            return SolbotEntry(date: Date(), snap: snap)
        } catch {
            return SolbotEntry(date: Date(), snap: saved(), offline: true)
        }
    }

    static func saved() -> SolbotSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: savedKey) else { return nil }
        return try? JSONDecoder().decode(SolbotSnapshot.self, from: data)
    }
}

// MARK: - Widget

struct SolbotWidget: Widget {
    let kind = "SolbotWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SolbotProvider()) { entry in
            SolbotWidgetView(entry: entry)
        }
        .configurationDisplayName("Solbot")
        .description("Worth now, today's real P&L and open trades.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct SolbotWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: SolbotEntry

    var body: some View {
        content
            .environment(\.colorScheme, .dark)
            .containerBackground(for: .widget) {
                if isHome { Theme.ground } else { Color.clear }
            }
    }

    private var isHome: Bool { family == .systemSmall || family == .systemMedium }

    @ViewBuilder private var content: some View {
        if let s = entry.snap {
            switch family {
            case .systemMedium: MediumView(s: s, offline: entry.offline)
            case .accessoryRectangular: RectangularView(s: s)
            case .accessoryInline: InlineView(s: s)
            default: SmallView(s: s, offline: entry.offline)
            }
        } else {
            switch family {
            case .accessoryInline: Text("Solbot · no data yet")
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Text("Solbot").font(.headline)
                    Text("Can't reach the bot yet").font(.caption)
                }
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Solbot").font(.subheadline).foregroundStyle(Theme.sub)
                    Text("Can't reach the bot yet").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    Text("Tries again in 15 min").font(.system(size: 10, design: .monospaced)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }
}

// MARK: - Pieces (black design, build 42: always dark, whatever the phone's appearance)

/// amber for "real money paused" (hot-market switch), green for "trading"
let realPausedColor = Color(hex: 0xF0C86E)
func realColor(_ on: Bool?) -> Color { on == nil ? Theme.sub : (on! ? Color.gain : realPausedColor) }

private func mono(_ text: String, _ color: Color = Theme.muted, size: CGFloat = 10, weight: Font.Weight = .regular) -> some View {
    Text(text).font(.system(size: size, weight: weight, design: .monospaced)).foregroundStyle(color).lineLimit(1)
        .minimumScaleFactor(0.7)
}

private func dot(_ c: Color) -> some View { Circle().fill(c).frame(width: 7, height: 7) }

/// dark tile: small grey label over a value
func blackTile(_ label: String, _ value: String, _ color: Color) -> some View {
    VStack(alignment: .leading, spacing: 1) {
        Text(label).font(.system(size: 11)).foregroundStyle(Theme.sub).lineLimit(1)
        Text(value).font(.system(size: 15, weight: .medium)).monospacedDigit().foregroundStyle(color)
            .lineLimit(1).minimumScaleFactor(0.7)
    }
    .padding(.horizontal, 12).padding(.vertical, 8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Theme.chip, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
}

private struct Footer: View {
    var s: SolbotSnapshot
    var offline: Bool
    var body: some View {
        mono((offline ? "offline · " : "") + "updated \(SolbotSnapshot.time(s.updatedAt)) · \(s.openTrades) open", Theme.faint)
    }
}

private struct SmallView: View {
    var s: SolbotSnapshot
    var offline: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                dot(realColor(s.realOn))
                Text("Solbot").font(.system(size: 12)).foregroundStyle(Theme.sub)
            }
            Spacer(minLength: 4)
            Text("Today").font(.system(size: 12)).foregroundStyle(Theme.sub)
            Text(Fmt.money(s.todayPnl)).font(.system(size: 28, weight: .medium)).monospacedDigit()
                .foregroundStyle(Color.tone(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.55)
            Text("\(Fmt.usd(s.worth)) worth").font(.system(size: 13)).monospacedDigit().foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Text(s.realOn == false ? "Paused · paper only" : s.realText)
                .font(.system(size: 11, weight: .medium)).foregroundStyle(realColor(s.realOn)).lineLimit(1)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Theme.chip, in: Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct MediumView: View {
    var s: SolbotSnapshot
    var offline: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        dot(realColor(s.realOn))
                        Text("Solbot · Worth now").font(.system(size: 12)).foregroundStyle(Theme.sub).lineLimit(1)
                    }
                    Text(Fmt.usd(s.worth)).font(.system(size: 30, weight: .medium)).monospacedDigit()
                        .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.55)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Today · \(s.tradesText)").font(.system(size: 12)).foregroundStyle(Theme.sub).lineLimit(1)
                    Text(Fmt.money(s.todayPnl)).font(.system(size: 30, weight: .medium)).monospacedDigit()
                        .foregroundStyle(Color.tone(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.55)
                }
            }
            HStack(spacing: 8) {
                blackTile("Real money", s.realText, realColor(s.realOn))
                blackTile(s.lastSymbol ?? "Latest trade", s.lastText ?? Fmt.dash, Color.tone(s.lastValue))
            }
            Spacer(minLength: 0)
            Footer(s: s, offline: offline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct RectangularView: View {
    var s: SolbotSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Solbot \(Fmt.usd(s.worth, digits: 0))").font(.headline).lineLimit(1).widgetAccentable()
            Text("\(Fmt.money(s.todayPnl)) today · \(s.tradesText)").font(.caption).monospacedDigit().lineLimit(1)
            Text("\(s.openTrades) open · real \(s.realText.lowercased())").font(.caption).monospacedDigit()
                .foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct InlineView: View {
    var s: SolbotSnapshot

    var body: some View {
        Label {
            Text("\(Fmt.money(s.todayPnl)) today · \(Fmt.usd(s.worth, digits: 0))")
        } icon: {
            Image(systemName: s.todayPnl < 0 ? "chart.line.downtrend.xyaxis" : "chart.line.uptrend.xyaxis")
        }
    }
}
