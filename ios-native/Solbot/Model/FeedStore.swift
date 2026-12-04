import Foundation
import SwiftUI

/// Polls the public feed every 10 seconds while the app is active.
@MainActor
final class FeedStore: ObservableObject {
    static let feedURL = URL(string: "https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-api")!
    static let pollSeconds: UInt64 = 10

    @Published private(set) var feed: Feed?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var error: String?
    @Published private(set) var isLoading = false

    private var pollTask: Task<Void, Never>?

    func start() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: FeedStore.pollSeconds * 1_000_000_000)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            var req = URLRequest(url: Self.feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let parsed = try FeedParse.feed(from: data)
            feed = parsed
            lastUpdated = Date()
            error = nil
        } catch is CancellationError {
            // app went to the background mid-request
        } catch {
            self.error = feed == nil ? "Can't reach the bot right now. Pull to retry." : "Offline — showing the last update."
        }
    }
}
