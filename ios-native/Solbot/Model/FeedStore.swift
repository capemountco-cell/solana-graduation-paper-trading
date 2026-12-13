import Foundation
import SwiftUI
import UIKit
import WidgetKit

/// Loads the feed: shows the last saved copy instantly on launch, then refreshes every 5 s while active.
/// Never spins forever: a failed request leaves the saved numbers on screen and offers Try again.
@MainActor
final class FeedStore: ObservableObject {
    static let feedURL = SolbotAPI.feedURL
    static let pollSeconds: UInt64 = 5

    @Published private(set) var feed: Feed?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var error: String?
    @Published private(set) var isLoading = false
    /// true while showing the copy saved on the phone (before the first live refresh succeeds)
    @Published private(set) var isFromCache = false
    /// true only when refreshes have kept failing for over a minute while the app is open: the only time the app shows a
    /// connection notice. Measured from the first failure (not from the data's age), so reopening the app after an hour
    /// doesn't flash "Last update 53m ago" while the first refresh reconnects.
    @Published private(set) var stale = false
    /// true from coming back to the app (with numbers older than 15 s) until the first refresh lands: the screen still
    /// shows the numbers from when the app was left, so Home marks them "Updating…" instead of passing them off as live
    @Published private(set) var catchingUp = false
    static let staleAfter: TimeInterval = 60
    private var failingSince: Date?

    private func updateStale() {
        let s = error != nil && failingSince.map { Date().timeIntervalSince($0) > Self.staleAfter } == true
        if s != stale { stale = s }
    }

    private var pollTask: Task<Void, Never>?
    private var session = FeedStore.makeSession()
    /// true until the first refresh after (re)opening the app has landed: that request gets a short timeout so a dead
    /// connection is dropped and retried within seconds instead of hanging for the full 12 s
    private var firstAfterOpen = true

    private static func makeSession() -> URLSession {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 12
        c.timeoutIntervalForResource = 20
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("solbot-feed.json")
    }

    init() {
        if let url = Self.cacheURL, let data = try? Data(contentsOf: url), let saved = try? FeedParse.feed(from: data) {
            feed = saved
            isFromCache = true
            lastUpdated = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        }
    }

    func start() {
        guard pollTask == nil else { return }
        failingSince = nil // back in the foreground: failures are counted afresh
        updateStale()
        catchingUp = lastUpdated.map { Date().timeIntervalSince($0) > 15 } ?? true
        // a request left hanging when the app went to the background must not block the first refresh back
        isLoading = false
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                self?.updateStale()
                // a failed refresh (often the first one after unlocking, while the phone reconnects) retries after 1 s
                let wait: UInt64 = self?.error == nil ? FeedStore.pollSeconds : 1
                try? await Task.sleep(nanoseconds: wait * 1_000_000_000)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Opening the app (user, Dec 13: "It needs to auto load I shouldn't have to pull down to refresh every time I open
    /// the app"): drop the old connections (sockets left from before iOS suspended the app can hang the first request
    /// until it times out) and start polling again at once, even if a poll loop survived (inactive -> active).
    func reopen() {
        stop()
        session.invalidateAndCancel()
        session = Self.makeSession()
        firstAfterOpen = true
        start()
    }

    /// Pull-to-refresh: waits for a refresh already in flight (the 5 s poll) instead of returning at once, then fetches
    /// fresh numbers, so the spinner stays until new data has landed; a light tap confirms it.
    func userRefresh() async {
        var waited = 0
        while isLoading && waited < 120 { try? await Task.sleep(nanoseconds: 100_000_000); waited += 1 }
        await refresh()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private var lastWidgetReload: Date?
    /// Ask iOS to redraw the Home/Lock Screen widgets with fresh numbers, at most once a minute (iOS budgets reloads).
    private func reloadWidgetsIfDue() {
        if let last = lastWidgetReload, Date().timeIntervalSince(last) < 60 { return }
        lastWidgetReload = Date()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func refresh() async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        do {
            var req = URLRequest(url: Self.feedURL)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            if firstAfterOpen { req.timeoutInterval = 8 } // the feed answers in 2-6 s; past 8 s the connection is dead
            let (data, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let parsed = try FeedParse.feed(from: data)
            feed = parsed
            firstAfterOpen = false
            lastUpdated = Date()
            error = nil
            failingSince = nil
            isFromCache = false
            catchingUp = false
            Notifier.process(parsed) // trade alerts (bought / sold / paused)
            Task { await LiveActivityController.shared.sync(parsed, allowStart: true) } // Lock Screen numbers
            reloadWidgetsIfDue() // the widget only refreshes on iOS's schedule otherwise, and kept stale numbers
            if let url = Self.cacheURL { try? data.write(to: url, options: .atomic) }
            updateStale()
        } catch is CancellationError {
            // went to the background mid-request
        } catch let e as URLError where e.code == .cancelled {
            // superseded request
        } catch {
            self.error = feed == nil ? "Can't reach the bot right now." : "Offline — showing the last update."
            if failingSince == nil { failingSince = Date() }
            catchingUp = false
            updateStale()
        }
    }
}
