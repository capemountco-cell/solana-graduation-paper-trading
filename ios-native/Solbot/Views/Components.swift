import SwiftUI
import UIKit

/// Rounded card used for every section.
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
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct StatTile: View {
    var label: String
    var value: String
    var tone: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(tone)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                .padding(.horizontal, 14).padding(.vertical, 10)
                .foregroundStyle(copied ? Color.gain : Color.white)
                .background(copied ? Color.gain.opacity(0.15) : Color.accentColor, in: Capsule())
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
            Text(label).font(.caption).foregroundStyle(.secondary)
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
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// "● Live · updated 4s ago" — re-renders itself every second without touching the rest of the screen.
struct FreshnessBadge: View {
    @EnvironmentObject private var store: FeedStore

    init() {}

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 6) {
                Circle().fill(store.error == nil && store.lastUpdated != nil ? Color.gain : Color.orange)
                    .frame(width: 8, height: 8)
                Text(store.lastUpdated == nil ? "Connecting…" : "Updated \(Fmt.ago(store.lastUpdated, now: ctx.date))")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }
}

/// Shared screen scaffold: grouped background, pull to refresh, freshness badge, loading/error states.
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
                    if let msg = store.error, store.feed != nil {
                        Text(msg).font(.caption).foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let feed = store.feed {
                        content(feed)
                    } else if let msg = store.error {
                        ContentUnavailableView("Offline", systemImage: "wifi.slash", description: Text(msg))
                            .padding(.top, 60)
                    } else {
                        ProgressView("Loading the bot…").padding(.top, 80)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .refreshable { await store.refresh() }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { FreshnessBadge() }
            }
        }
    }
}
