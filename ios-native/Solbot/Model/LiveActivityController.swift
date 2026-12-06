import ActivityKit
import Foundation
import UIKit

/// Keeps one Live Activity (Lock Screen + Dynamic Island) showing worth, today's real P&L, open trades and loss-stop room.
/// Local updates only (no push): started when the app comes to the foreground, updated on every new feed (at most once
/// per 5 s, and only when something changed or a minute has passed), also from background refresh. iOS ends a Live
/// Activity after 8 hours; an old or ended one is replaced the next time the app is opened.
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()
    nonisolated static let enabledKey = "liveActivity.on"
    /// on unless the user turned it off
    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
    static var systemAllows: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    private static let minGap: TimeInterval = 5
    private static let refreshEvery: TimeInterval = 60
    /// replace an activity before iOS's 8-hour limit ends it
    private static let maxAge: TimeInterval = 7.5 * 3600
    private static let staleAfter: TimeInterval = 30 * 60

    private typealias SolbotActivity = Activity<SolbotActivityAttributes>
    private var lastSent: SolbotSnapshot?
    private var lastSentAt: Date?
    /// one start per foreground: if the user swipes the activity away, it comes back only the next time the app is opened
    private var triedStart = false

    private init() {}

    private var running: SolbotActivity? {
        SolbotActivity.activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    /// App opened / back in the foreground: clear out old activities, then start or refresh one.
    func foreground(_ feed: Feed?) {
        triedStart = false
        Task {
            await endExpired()
            if let feed { await sync(feed, allowStart: true) }
        }
    }

    func setEnabled(_ on: Bool, feed: Feed?) {
        if on { foreground(feed) } else { Task { await endAll() } }
    }

    /// Called with every new feed. `allowStart` is false from background refresh (iOS only lets the app start one while open).
    func sync(_ feed: Feed, allowStart: Bool) async {
        guard Self.enabled, Self.systemAllows else {
            await endAll()
            return
        }
        let snap = SolbotSnapshot(feed: feed)
        let now = Date()
        if let activity = running {
            if let at = lastSentAt, now.timeIntervalSince(at) < Self.minGap { return }
            if let last = lastSent, last.sameValues(snap), let at = lastSentAt, now.timeIntervalSince(at) < Self.refreshEvery {
                return
            }
            lastSent = snap
            lastSentAt = now
            await activity.update(ActivityContent(state: snap, staleDate: now.addingTimeInterval(Self.staleAfter)))
        } else if allowStart, !triedStart, UIApplication.shared.applicationState == .active {
            triedStart = true
            do {
                _ = try SolbotActivity.request(
                    attributes: SolbotActivityAttributes(startedAt: now),
                    content: ActivityContent(state: snap, staleDate: now.addingTimeInterval(Self.staleAfter)),
                    pushType: nil
                )
                lastSent = snap
                lastSentAt = now
            } catch {
                // Live Activities off, too many running, or app not in the foreground: try again next time it opens
            }
        }
    }

    private func endExpired() async {
        let now = Date()
        for activity in SolbotActivity.activities {
            let old = now.timeIntervalSince(activity.attributes.startedAt) > Self.maxAge
            let gone = activity.activityState == .ended || activity.activityState == .dismissed
            if old || gone { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        if running == nil { lastSent = nil; lastSentAt = nil }
    }

    private func endAll() async {
        for activity in SolbotActivity.activities { await activity.end(nil, dismissalPolicy: .immediate) }
        lastSent = nil
        lastSentAt = nil
    }
}
