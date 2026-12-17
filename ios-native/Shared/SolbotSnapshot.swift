import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// The public feed both the app and the widget extension read (the widget fetches it itself: no shared container).
enum SolbotAPI {
    static let feedURL = URL(string: "https://qxicmbqqyedtggaowvrr.supabase.co/functions/v1/solbot-api?lite=1")!
}

/// The few real-money numbers the Home/Lock Screen widget and the Live Activity show. Built from a parsed `Feed`
/// the same way in the app and the widget, so both always agree.
struct SolbotSnapshot: Codable, Hashable {
    /// cash-out worth (wallet + open trades), falling back to the live wallet value
    var worth: Double?
    /// sum of closed real trades sold since midnight Pacific
    var todayPnl: Double
    var todayTrades: Int
    var openTrades: Int
    /// how much more closed trades can lose before real trading pauses itself (same rule as the Home tile)
    var lossRoom: Double?
    /// latest real trade: symbol, "+$1.23" / "open +4.0%", and the number that colors it
    var lastSymbol: String?
    var lastText: String?
    var lastValue: Double?
    var updatedAt: Date
    /// hot-market switch: true = real money is trading, false = paused (paper only), nil = unknown (older feed)
    var realOn: Bool? = nil
    /// today's closed real trades that made money (nil on snapshots saved by older builds)
    var todayWon: Int? = nil
    /// Keep is on for the open coin(s)
    var keepOn: Bool? = nil
    /// true while real money is off: every number above is the test account (real Jupiter prices, no real money),
    /// which restarts every midnight Pacific (user, Dec 17: "All I see is this", the lock screen showed $0.00 of real money)
    var paperMode: Bool? = nil
    /// the week's best paper coin in a strategy that passes the check ("inu", +842%)
    var bestSymbol: String? = nil
    var bestPct: Double? = nil

    /// Midnight in America/Los_Angeles: "today" for real trading, whatever the phone's own time zone is.
    static func pacificStartOfDay(_ now: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .current
        return cal.startOfDay(for: now)
    }

    init(worth: Double?, todayPnl: Double, todayTrades: Int, openTrades: Int, lossRoom: Double?,
         lastSymbol: String?, lastText: String?, lastValue: Double?, updatedAt: Date, realOn: Bool? = nil) {
        self.worth = worth
        self.todayPnl = todayPnl
        self.todayTrades = todayTrades
        self.openTrades = openTrades
        self.lossRoom = lossRoom
        self.lastSymbol = lastSymbol
        self.lastText = lastText
        self.lastValue = lastValue
        self.updatedAt = updatedAt
        self.realOn = realOn
    }

    init(feed: Feed, now: Date = Date()) {
        updatedAt = now
        realOn = feed.scoreboard?.realOn
        bestSymbol = feed.bigWins.first?.symbol
        bestPct = feed.bigWins.first?.pnlPct
        if realOn != true, let test = feed.paper {
            // real money off: show the test account instead of an idle real wallet
            paperMode = true
            let trades = feed.paperTrades.filter { !Feed.hiddenStatuses.contains($0.status) }
            let openTrades = trades.filter { $0.isOpen }
            let openPnl = openTrades.compactMap { $0.openPnl }.reduce(0, +)
            worth = test.balance.map { $0 + openPnl }
            todayPnl = (test.pnl ?? 0) + openPnl
            todayTrades = test.trades.map { Int($0) } ?? trades.filter { $0.status == "closed" }.count
            todayWon = test.wins.map { Int($0) }
            self.openTrades = openTrades.count
            lossRoom = nil
            keepOn = nil
            let latest = trades.max { ($0.buyTs ?? .distantPast) < ($1.buyTs ?? .distantPast) }
            lastSymbol = latest?.symbol
            if let t = latest {
                if t.isOpen {
                    lastText = t.nowPct.map { "open \(Fmt.pct($0))" } ?? "open"
                    lastValue = t.nowPct
                } else {
                    lastText = Fmt.money(t.pnl)
                    lastValue = t.pnl
                }
            }
            return
        }
        paperMode = false
        let trades = feed.shownLiveTrades
        let start = Self.pacificStartOfDay(now)
        let today = trades.filter { $0.status == "closed" && ($0.sellTs.map { $0 >= start } ?? false) }
        let openInList = trades.filter { $0.isOpen }.count
        let put = feed.cashout?.putIn ?? feed.live?.deposit
        let latest = trades.max { ($0.buyTs ?? .distantPast) < ($1.buyTs ?? .distantPast) }

        worth = feed.cashout?.worth ?? feed.live?.walletUsd
        // "today if sold now": the scoreboard's closed + open result when the feed has it
        todayPnl = feed.scoreboard?.todayTotal ?? today.compactMap { $0.pnl }.reduce(0, +)
        todayTrades = today.count
        todayWon = today.filter { ($0.pnl ?? 0) > 0 }.count
        openTrades = feed.live?.open.map { Int($0) } ?? openInList
        if let put, put > 0 {
            lossRoom = max(0, put * LiveRules.lossStopPct + min(0, feed.live?.pnl ?? 0))
        } else {
            lossRoom = nil
        }
        lastSymbol = latest?.symbol
        if let t = latest {
            if t.isOpen {
                lastText = t.nowPct.map { "open \(Fmt.pct($0))" } ?? "open"
                lastValue = t.nowPct
            } else if t.status == "stuck" {
                lastText = "stuck"
                lastValue = -1
            } else {
                lastText = Fmt.money(t.pnl)
                lastValue = t.pnl
            }
        }
        keepOn = feed.scoreboard?.keepOn
    }

    /// equal apart from the time stamp (used to skip Live Activity updates that change nothing)
    func sameValues(_ other: SolbotSnapshot) -> Bool {
        var a = self
        a.updatedAt = other.updatedAt
        return a == other
    }

    var tradesText: String { todayTrades == 1 ? "1 trade" : "\(todayTrades) trades" }

    /// "Trading" / "Paused" for the real-money tile (hot-market switch)
    /// "2 won · 3 lost" / "no trades yet"
    var wonLostText: String {
        if todayTrades == 0 { return "no trades yet" }
        let w = todayWon ?? 0
        return "\(w) won · \(max(0, todayTrades - w)) lost"
    }

    /// "Best paper coin this week: inu +842%"
    var bestText: String? {
        guard let sym = bestSymbol, let p = bestPct else { return nil }
        return "Best paper coin this week: \(sym) \(Fmt.pct(p, digits: 0))"
    }

    var realText: String { realOn == nil ? "—" : (realOn! ? "Trading" : "Paused") }

    /// "3:42 PM"
    static func time(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm a"
        return f.string(from: d)
    }

    static let sample = SolbotSnapshot(worth: 1234.56, todayPnl: 12.34, todayTrades: 5, openTrades: 1, lossRoom: 312,
                                       lastSymbol: "BONK", lastText: "+$3.21", lastValue: 3.21, updatedAt: Date(),
                                       realOn: true)
}

#if canImport(ActivityKit)
/// Live Activity on the Lock Screen / Dynamic Island: started and updated by the app, drawn by the widget extension.
struct SolbotActivityAttributes: ActivityAttributes {
    typealias ContentState = SolbotSnapshot
    /// when this activity started (iOS ends a Live Activity after 8 hours; the app restarts it on the next foreground)
    var startedAt: Date
}
#endif
