import Foundation
import SwiftUI

/// Loads the feed: shows the last saved copy instantly on launch, then refreshes every 5 s while active.
/// Never spins forever: a failed request leaves the saved numbers on screen and offers Try again.
@MainActor
final class FeedStore: ObservableObject {
    static let feedURL = URL(string: "https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-api?lite=1")!
    static let pollSeconds: UInt64 = 5

    @Published private(set) var feed: Feed?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var error: String?
    @Published private(set) var isLoading = false
    /// true while showing the copy saved on the phone (before the first live refresh succeeds)
    @Published private(set) var isFromCache = false
    /// true only when refreshes have been failing and the numbers are more than a minute old: the only time the app
    /// shows a connection notice (a brief blip is ignored)
    @Published private(set) var stale = false
    static let staleAfter: TimeInterval = 60

    private func updateStale() {
        let old = Date().timeIntervalSince(lastUpdated ?? .distantPast) > Self.staleAfter
        let s = error != nil && old
        if s != stale { stale = s }
    }

    private var pollTask: Task<Void, Never>?
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 12
        c.timeoutIntervalForResource = 20
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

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
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                self?.updateStale()
                try? await Task.sleep(nanoseconds: FeedStore.pollSeconds * 1_000_000_000)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refresh() async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        do {
            var req = URLRequest(url: Self.feedURL)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let parsed = try FeedParse.feed(from: data)
            feed = parsed
            lastUpdated = Date()
            error = nil
            isFromCache = false
            Notifier.process(parsed) // trade alerts (bought / sold / paused)
            if let url = Self.cacheURL { try? data.write(to: url, options: .atomic) }
            updateStale()
        } catch is CancellationError {
            // went to the background mid-request
        } catch let e as URLError where e.code == .cancelled {
            // superseded request
        } catch {
            self.error = feed == nil ? "Can't reach the bot right now." : "Offline — showing the last update."
            updateStale()
        }
    }
}
