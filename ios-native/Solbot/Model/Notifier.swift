import Foundation
import UserNotifications
import BackgroundTasks

/// Trade alerts from the app itself: compares each new feed with the last one it saw and posts a notification when a
/// real-money trade is bought or sold, a sale gets stuck, or real trading is paused (loss limit). Practice-account trades
/// alert too when the user turns that on in Settings.
/// Runs on every refresh while the app is open and in iOS background refresh while it is closed. Background refresh is
/// scheduled by iOS (typically every 15-60 minutes, less often in Low Power Mode), so alerts can arrive late when the
/// app has not been opened for a while; they never arrive twice.
enum Notifier {
    static let refreshTask = "com.capemount.solbot.refresh"
    private static let seenKey = "notifier.seen.v1"
    private static let armedKey = "notifier.armed.v1"
    static let practiceKey = "notifier.practice"
    static let realKey = "notifier.real"
    /// real-money alerts are on unless the user turned them off; practice alerts are off unless turned on
    static var realOn: Bool { UserDefaults.standard.object(forKey: realKey) as? Bool ?? true }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// trade id -> last status seen ("open", "closed", ...)
    private static func loadSeen() -> [String: String]? {
        UserDefaults.standard.dictionary(forKey: seenKey) as? [String: String]
    }

    static func process(_ feed: Feed) {
        let practice = UserDefaults.standard.bool(forKey: practiceKey), realOnNow = realOn
        // every trade is remembered either way, so switching a toggle on later never replays old trades
        let trades = feed.liveTrades.map { ($0, true) } + feed.paperTrades.map { ($0, false) }
        let previous = loadSeen()
        var next: [String: String] = [:]
        for (t, real) in trades {
            let key = (real ? "L" : "P") + t.id
            next[key] = t.status
            guard let previous else { continue } // first run: remember everything, alert nothing
            let before = previous[key]
            if before == t.status || !(real ? realOnNow : practice) { continue }
            if t.isOpen, before == nil {
                post(id: key + "buy", title: real ? "Bought \(t.symbol)" : "Paper: bought \(t.symbol)",
                     body: [Fmt.usd(t.size) + (real ? " of real money" : " (fake money)"), riskText(t)].compactMap { $0 }.joined(separator: " · "))
            } else if t.status == "closed", before != "closed" {
                let pnl = Fmt.money(t.pnl)
                post(id: key + "sell", title: real ? "Sold \(t.symbol) \(pnl)" : "Paper: sold \(t.symbol) \(pnl)",
                     body: [t.exitReason, t.size.map { "on " + Fmt.usd($0) }].compactMap { $0 }.joined(separator: " · "))
            } else if real, t.status == "stuck", before != t.status {
                // failed buys move no money, so they don't alert (and are hidden from the lists)
                post(id: key + t.status, title: "Can't sell \(t.symbol)", body: "The bot keeps trying. Check the Activity tab.")
            }
        }
        UserDefaults.standard.set(next, forKey: seenKey)

        // real trading switched off (the bot pauses itself at the daily / total loss limit)
        if let live = feed.live, live.isSetUp {
            let was = UserDefaults.standard.object(forKey: armedKey) as? Bool
            if was == true, !live.armed, realOn {
                post(id: "disarmed-\(Int(Date().timeIntervalSince1970))", title: "Real trading paused",
                     body: "The bot stopped buying with real money (loss limit or switched off). Your wallet is untouched.")
            }
            UserDefaults.standard.set(live.armed, forKey: armedKey)
        }
    }

    private static func riskText(_ t: ExecTrade) -> String? {
        guard let r = t.risk else { return nil }
        return "rug risk \(r)/8"
    }

    private static func post(id: String, title: String, body: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
    }

    // MARK: - Background refresh (app closed)

    static func registerBackground() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTask, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            scheduleBackground()
            let work = Task {
                if let feed = try? await fetchFeed() {
                    process(feed)
                    await LiveActivityController.shared.sync(feed, allowStart: false)
                }
                task.setTaskCompleted(success: true)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    static func scheduleBackground() {
        let req = BGAppRefreshTaskRequest(identifier: refreshTask)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 5 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    static func fetchFeed() async throws -> Feed {
        var req = URLRequest(url: FeedStore.feedURL, timeoutInterval: 15)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: req)
        return try FeedParse.feed(from: data)
    }
}

/// Shows alerts as banners even while the app is open.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .sound, .list] }
}
