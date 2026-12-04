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
        if let msg = store.error {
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
            .refreshable { await store.refresh() }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { FreshnessPill() }
            }
        }
    }
}
