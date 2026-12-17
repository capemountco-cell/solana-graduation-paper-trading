import Foundation

/// The public, read-only Solbot feed (same JSON the website uses). Postgres numerics arrive as strings,
/// so every value goes through the tolerant `num` / `str` / `date` helpers below; nothing is force-unwrapped.
struct Feed {
    var generated: Date?
    var overview: Overview
    var paper: PaperAccount?
    var paperTrades: [ExecTrade]
    var live: LiveAccount?
    var liveTrades: [ExecTrade]
    var strategies: [Strategy]
    var open: [Position]
    var trades: [PaperTrade]
    var movers: [Mover]
    var risk: [RiskBucket] = []
    var riskSkipAt: Int = 6
    var holdTest: [HoldRow] = []
    var holdCurrentMin: Int = 60
    var after: AfterSummary? = nil
    var lab: [LabStrategy] = []
    /// plain-English summaries of the Lab (written hourly by an AI model from the numbers)
    var labOverall: String? = nil
    var labNotes: [String: String] = [:]
    /// cash-out check: SOL price now, money put in, and the result split into trading vs SOL's price
    var cashout: CashOutCheck? = nil
    /// Home "Am I up?" numbers: today, since the last rule change, all time, and whether picking/selling work
    var scoreboard: Scoreboard? = nil
    /// "Ready for real money?" (feed key `paper_check`, view solbot.v_paper_check): each strategy's last 100 paper trades
    var paperCheck: [PaperCheckRow] = []
    /// the real-price test account's record since real money was switched off (feed key `paper_test`)
    var paperTest: PaperTestRecord? = nil
    /// the week's biggest paper winners (+100% or more) in strategies that pass the check (feed key `big_wins`)
    var bigWins: [BigWin] = []
}

/// One coin a passing paper strategy sold for +100% or more in the last 7 days, and what the test account made on it.
struct BigWin: Identifiable {
    var id: String
    var symbol: String
    var strategy: String
    var pnlPct: Double?
    var peakPct: Double?
    var entry: Date?
    var exit: Date?
    /// the real-price test account's result on the same coin (nil = it didn't buy it)
    var testPct: Double?
}

/// One strategy's last 100 closed paper trades (user, Dec 17: "see how things are going with the 100 plus trades").
/// Big winners are the point ("keep a loss low but always obtain the major coins"): `passes` = 100 trades, average above 0%,
/// still above 0% without the single best trade (`avgWoTop1`), and at most 30% of trades going to zero.
struct PaperCheckRow: Identifiable {
    var id: String
    var name: String
    var trades: Double?
    var avgPct: Double?
    var avgWoTop1: Double?
    var avgWoTop3: Double?
    var avgWinPct: Double?
    var avgLossPct: Double?
    var doublePct: Double?
    var bestPct: Double?
    var medianPct: Double?
    var winPct: Double?
    var zeroPct: Double?
    var from: Date?
    var passes: Bool
}

/// The test account (real Jupiter prices, no real money) since real money was switched off.
struct PaperTestRecord {
    var trades: Double?
    var wins: Double?
    var pnl: Double?
    var traded: Double?
    var since: Date?
    /// the test account's starting balance and strategy (kv challenger, reset every midnight Pacific)
    var start: Double? = nil
    var strategy: String? = nil
}

/// The answer-first numbers on Home (feed key `scoreboard`, view solbot.v_scoreboard). Real money only.
struct Scoreboard {
    var todayClosed: Double?
    var todayClosedN: Double?
    var todayWon: Double?
    var todayLost: Double?
    var todayWonUsd: Double?
    var todayLostUsd: Double?
    var openPnl: Double?
    var openN: Double?
    var bestSymbol: String?
    var bestUsd: Double?
    var worstSymbol: String?
    var worstUsd: Double?
    var sinceLabel: String?
    var sinceTs: Date?
    var sinceTarget: Double?
    var sinceUsd: Double?
    var sinceN: Double?
    var allTimeUsd: Double?
    var putUsd: Double?
    var wfN: Double?
    var wfUsd: Double?
    var picksN: Double?
    var picksUp50: Double?
    var picksUp5x: Double?
    var lossStopOn: Bool
    var lossStopPct: Double?
    /// hot-market switch (Dec 8): real money buys only while the main strategy's last 10 paper trades average a profit
    var realOn: Bool? = nil
    var realGateAvg: Double? = nil
    /// user tapped Keep: open real coins are held up to 3 h (solbot-control / kv keep)
    var keepOn: Bool? = nil

    /// today's result if everything open were sold now: closed trades plus open trades at their sell value
    var todayTotal: Double? {
        guard todayClosed != nil || openPnl != nil else { return nil }
        return (todayClosed ?? 0) + (openPnl ?? 0)
    }
    /// all-time real result as a share of the money put in (percent)
    var allTimePct: Double? {
        guard let a = allTimeUsd, let p = putUsd, p > 0 else { return nil }
        return a / p * 100
    }
}

/// "Cash out now?" numbers (real-money wallet). Money put in = the wallet's SOL when the bot started (at that day's
/// price) plus later deposits, minus withdrawals. The result splits into what trading did and what SOL's price did.
struct CashOutCheck {
    var solUsd: Double?
    var solChange24h: Double?
    var solHigh24h: Double?
    var solLow24h: Double?
    var start: Date?
    var putIn: Double?
    var putInSol: Double?
    var deposits: Double?
    var worth: Double?
    var openUsd: Double?
    var openTrades: Double?
    var total: Double?
    var trading: Double?
    var solEffect: Double?
    var breakevenSol: Double?
    var avgInSol: Double?

    var ready: Bool { (putIn ?? 0) > 0 && worth != nil && solUsd != nil }
    /// profit above what was put in (never negative): what can be taken out while the original money keeps trading
    var profitUsd: Double? { total.map { max(0, $0) } }
    var profitSol: Double? {
        guard let p = profitUsd, let s = solUsd, s > 0 else { return nil }
        return p / s
    }
}

/// A running strategy in the Lab: paper results since Dec 3 (rugs count as -100%), split into an older and a newer half.
struct LabStrategy: Identifiable {
    var id: String
    var name: String
    var desc: String?
    var isLive: Bool
    var trades: Double?
    var rugs: Double?
    var winPct: Double?
    var avgPct: Double?
    var firstHalfPct: Double?
    var secondHalfPct: Double?
    var openNow: Double?
}

/// Time-limit test: past trades replayed with a different time limit (same stop and trailing stop).
struct HoldRow: Identifiable {
    var minutes: Int
    var trades: Double?
    var avgPct: Double?
    var firstHalfPct: Double?
    var secondHalfPct: Double?
    var id: Int { minutes }
}

/// Where prices went in the hour after the bot sold (practice account trades).
struct AfterSummary {
    var trades: Double?
    var lower1h: Double?
    var avg1hPct: Double?
    var ran50: Double?
}

/// Rug risk score: how many of 8 rug warning signs a coin showed when it signalled (0-8).
struct RiskBucket: Identifiable {
    var score: Int
    var trades: Double?
    var rugs: Double?
    var rugPct: Double?
    var avgPct: Double?
    var id: Int { score }
}

struct Overview {
    var solUsd: Double?
    var graduations: Double?
    var ticks10m: Double?
    var lastTick: Date?
    var safetyChecked: Double?
    var safetyPassed: Double?
}

/// The fake-money test account: mirrors one strategy with real Jupiter quotes.
struct PaperAccount {
    var strategy: String?
    var bankroll: Double?
    var pnl: Double?
    var trades: Double?
    var wins: Double?
    var open: Double?
    var sizePct: Double?
    var maxOpen: Double?
    var lastRun: Date?
    var paperSameTrades: Double?
    var realSameTrades: Double?
    /// twin of real money: same starting money (and deposits) and rules, counting only trades since `since`
    var twin: Bool = false
    var since: Date? = nil
    var liveTradesSince: Double? = nil
    var livePnlSince: Double? = nil

    var balance: Double? { bankroll.map { $0 + (pnl ?? 0) } }
    var winRate: Double? {
        guard let t = trades, t > 0 else { return nil }
        return (wins ?? 0) / t * 100
    }
    var returnPct: Double? {
        guard let b = bankroll, b > 0, let p = pnl else { return nil }
        return p / b * 100
    }
}

/// The optional live account (real money). Only the wallet's public address and on-chain value; never keys.
struct LiveAccount {
    var armed: Bool
    var deposit: Double?
    var walletUsd: Double?
    var walletAddress: String?
    var solUsd: Double?
    var trades: Double?
    var wins: Double?
    var open: Double?
    var pnl: Double?
    /// total $ that went into closed real trades (what was put at risk to make `pnl`)
    var risked: Double? = nil

    var isSetUp: Bool { walletAddress != nil }
    /// Profit above the deposit that can be sent out (never negative), in dollars and SOL.
    var withdrawableUsd: Double? {
        guard let w = walletUsd, let d = deposit else { return nil }
        return max(0, w - d)
    }
    var withdrawableSol: Double? {
        guard let usd = withdrawableUsd, let p = solUsd, p > 0 else { return nil }
        return usd / p
    }
}

struct ExecTrade: Identifiable {
    var id: String
    var symbol: String
    var status: String
    var size: Double?
    var pnl: Double?
    var paperPnl: Double?
    var buyTs: Date?
    var sellTs: Date?
    var exitReason: String?
    var risk: Int? = nil
    var riskList: [String] = []
    var afterPeakPct: Double? = nil
    var after1hPct: Double? = nil
    /// open trades: price move since the buy, and the time limit (minutes) after which the bot sells
    var nowPct: Double? = nil
    var holdLimitMin: Double? = nil
    /// real trades: strategy, sell value of what is still held, money already taken back (take-back sell), and when
    var strategy: String? = nil
    var heldUsd: Double? = nil
    var takenBackUsd: Double? = nil
    var halfTs: Date? = nil
    var isOpen: Bool { ["open", "buying", "selling"].contains(status) }
    /// the stake already came back from the take-back sell
    var stakeBack: Bool { halfTs != nil }
    /// open trade's dollar result if sold now: what is held plus what came back, minus what went in
    var openPnl: Double? {
        guard isOpen, let size else { return nil }
        guard heldUsd != nil || takenBackUsd != nil else { return nowPct.map { size * $0 / 100 } }
        return (heldUsd ?? size) + (takenBackUsd ?? 0) - size
    }
}

struct Strategy: Identifiable {
    var id: String
    var name: String
    var desc: String?
    var trades: Double?
    var winRate: Double?
    var totalPnl: Double?
    var avgPnl: Double?
    var ciLow: Double?
    var ciHigh: Double?
    var active: Bool
    var focus: Bool
}

struct Position: Identifiable {
    var id: String
    var strategy: String
    var symbol: String
    var unrealPct: Double?
    var entryTs: Date?
    var liq: Double?
    var risk: Int? = nil
    var riskList: [String] = []
}

struct PaperTrade: Identifiable {
    var id: String
    var strategy: String
    var symbol: String
    var pnl10: Double?
    var peakPct: Double?
    var exitReason: String?
    var exitTs: Date?
}

struct Mover: Identifiable {
    var id: String
    var symbol: String
    var best5Pct: Double?
    var best5Min: Double?
    var grad: Date?
}

// MARK: - Parsing

typealias JSONObject = [String: Any]

enum FeedParse {
    static func num(_ v: Any?) -> Double? {
        switch v {
        case let n as NSNumber:
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
            let d = n.doubleValue
            return d.isFinite ? d : nil
        case let s as String:
            guard let d = Double(s.trimmingCharacters(in: .whitespaces)), d.isFinite else { return nil }
            return d
        default:
            return nil
        }
    }

    static func str(_ v: Any?) -> String? {
        switch v {
        case let s as String: return s.isEmpty ? nil : s
        case let n as NSNumber:
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
            return n.stringValue
        default: return nil
        }
    }

    static func bool(_ v: Any?) -> Bool? {
        if let n = v as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue }
        return nil
    }

    private static let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// Unix seconds (number or numeric string) or an ISO-8601 string.
    static func date(_ v: Any?) -> Date? {
        if let s = v as? String, Double(s) == nil {
            let t = s.replacingOccurrences(of: " ", with: "T")
            return isoFrac.date(from: t) ?? iso.date(from: t)
        }
        return num(v).map { Date(timeIntervalSince1970: $0) }
    }

    static func obj(_ v: Any?) -> JSONObject? { v as? JSONObject }
    static func strings(_ v: Any?) -> [String] { (v as? [Any])?.compactMap { $0 as? String } ?? [] }
    static func int(_ v: Any?) -> Int? { num(v).map { Int($0) } }
    static func list(_ v: Any?) -> [JSONObject] { (v as? [Any])?.compactMap { $0 as? JSONObject } ?? [] }

    static func feed(from data: Data) throws -> Feed {
        guard let root = try JSONSerialization.jsonObject(with: data) as? JSONObject else {
            throw URLError(.cannotParseResponse)
        }
        let o = obj(root["overview"]) ?? [:]
        return Feed(
            generated: date(root["generated"]),
            overview: Overview(
                solUsd: num(o["sol_usd"]),
                graduations: num(o["graduations"]),
                ticks10m: num(o["ticks_10m"]),
                lastTick: date(o["last_tick"]),
                safetyChecked: num(o["safety_checked"]),
                safetyPassed: num(o["safety_passed"])
            ),
            paper: obj(root["exec"]).map(FeedParse.paper),
            paperTrades: list(root["exec_trades"]).map(FeedParse.execTrade),
            live: obj(root["exec_live"]).map(FeedParse.live),
            liveTrades: list(root["exec_live_trades"]).map(FeedParse.execTrade),
            strategies: list(root["strategies"]).enumerated().map { i, s in
                let id = str(s["id"]) ?? "strategy_\(i)"
                return Strategy(
                    id: id,
                    name: str(s["name"]) ?? id,
                    desc: str(s["desc"]),
                    trades: num(s["trades"]),
                    winRate: num(s["win_rate"]),
                    totalPnl: num(s["total_pnl"]),
                    avgPnl: num(s["avg_pnl"]),
                    ciLow: num(s["ci90_low"]),
                    ciHigh: num(s["ci90_high"]),
                    active: bool(s["active"]) ?? true,
                    focus: bool(s["focus"]) ?? bool(s["active"]) ?? true
                )
            },
            open: list(root["open"]).enumerated().map { i, p in
                Position(
                    id: str(p["id"]) ?? "open_\(i)",
                    strategy: str(p["strategy"]) ?? "",
                    symbol: str(p["symbol"]) ?? String((str(p["mint"]) ?? "?").prefix(6)),
                    unrealPct: num(p["unreal_pct"]),
                    entryTs: date(p["entry_ts"]),
                    liq: num(p["liq"]),
                    risk: int(p["risk_flags"]),
                    riskList: strings(p["risk_list"])
                )
            },
            trades: list(root["trades"]).enumerated().map { i, t in
                PaperTrade(
                    id: str(t["id"]) ?? "trade_\(i)",
                    strategy: str(t["strategy"]) ?? "",
                    symbol: str(t["symbol"]) ?? String((str(t["mint"]) ?? "?").prefix(6)),
                    pnl10: num(t["pnl10"]),
                    peakPct: num(t["peak_pct"]),
                    exitReason: str(t["exit_reason"]),
                    exitTs: date(t["exit_ts"])
                )
            },
            movers: list(root["movers"]).enumerated().map { i, m in
                Mover(
                    id: str(m["mint"]) ?? "mover_\(i)",
                    symbol: str(m["symbol"]) ?? "?",
                    best5Pct: num(m["best5_pct"]),
                    best5Min: num(m["best5_min"]),
                    grad: date(m["grad_ts"])
                )
            },
            risk: list(root["risk"]).compactMap { r in
                guard let s = int(r["risk_flags"]) else { return nil }
                return RiskBucket(score: s, trades: num(r["n"]), rugs: num(r["rugs"]), rugPct: num(r["rug_pct"]),
                                  avgPct: num(r["avg_adj_pct"]))
            },
            riskSkipAt: int(root["risk_skip_at"]) ?? 6,
            holdTest: list(root["hold_test"]).compactMap { r in
                guard let m = int(r["hold_min"]) else { return nil }
                return HoldRow(minutes: m, trades: num(r["trades"]), avgPct: num(r["avg_pct"]),
                               firstHalfPct: num(r["avg_pct_first_half"]), secondHalfPct: num(r["avg_pct_second_half"]))
            },
            holdCurrentMin: int(root["hold_current_min"]) ?? 60,
            after: obj(root["after"]).map { a in
                AfterSummary(trades: num(a["trades"]), lower1h: num(a["lower_1h_later"]), avg1hPct: num(a["avg_1h_later_pct"]),
                             ran50: num(a["ran_50_more"]))
            },
            lab: list(root["lab"]).compactMap { r in
                guard let id = str(r["strategy"]) else { return nil }
                return LabStrategy(id: id, name: str(r["name"]) ?? id, desc: str(r["description"]), isLive: bool(r["is_live"]) ?? false,
                                   trades: num(r["trades"]), rugs: num(r["rugs"]), winPct: num(r["win_pct"]), avgPct: num(r["avg_pct"]),
                                   firstHalfPct: num(r["first_half_pct"]), secondHalfPct: num(r["second_half_pct"]), openNow: num(r["open_now"]))
            },
            labOverall: str(obj(root["lab_explain"])?["overall"] ?? nil),
            labNotes: (obj(obj(root["lab_explain"])?["strategies"]) ?? [:]).compactMapValues { str($0) },
            cashout: obj(root["cashout"]).map { c in
                CashOutCheck(solUsd: num(c["sol_usd"]), solChange24h: num(c["sol_chg24_pct"]), solHigh24h: num(c["sol_high24"]),
                             solLow24h: num(c["sol_low24"]), start: date(c["start_ts"]), putIn: num(c["put_usd"]),
                             putInSol: num(c["put_sol"]), deposits: num(c["deposits"]), worth: num(c["worth_usd"]),
                             openUsd: num(c["open_usd"]), openTrades: num(c["open_trades"]), total: num(c["total_usd"]),
                             trading: num(c["trading_usd"]), solEffect: num(c["sol_effect_usd"]),
                             breakevenSol: num(c["breakeven_sol_usd"]), avgInSol: num(c["avg_in_sol_usd"]))
            },
            scoreboard: obj(root["scoreboard"]).map(FeedParse.scoreboard),
            paperCheck: list(root["paper_check"]).compactMap { r in
                guard let id = str(r["strategy"]) else { return nil }
                return PaperCheckRow(id: id, name: str(r["name"]) ?? id, trades: num(r["n"]), avgPct: num(r["avg_pct"]),
                                     avgWoTop1: num(r["avg_wo_top1_pct"]), avgWoTop3: num(r["avg_wo_top3_pct"]),
                                     avgWinPct: num(r["avg_win_pct"]), avgLossPct: num(r["avg_loss_pct"]),
                                     doublePct: num(r["double_pct"]), bestPct: num(r["best_pct"]), medianPct: num(r["median_pct"]),
                                     winPct: num(r["win_pct"]), zeroPct: num(r["zero_pct"]), from: date(r["from_ts"]),
                                     passes: bool(r["passes"]) ?? false)
            },
            paperTest: obj(root["paper_test"]).map { t in
                PaperTestRecord(trades: num(t["trades"]), wins: num(t["wins"]), pnl: num(t["pnl_usd"]),
                                traded: num(t["traded_usd"]), since: date(t["since_ts"]),
                                start: num(t["start_usd"]), strategy: str(t["strategy"]))
            },
            bigWins: list(root["big_wins"]).compactMap { w in
                guard let id = str(w["mint"]) else { return nil }
                return BigWin(id: id, symbol: str(w["symbol"]) ?? "?", strategy: str(w["strategy"]) ?? "",
                              pnlPct: num(w["pnl_pct"]), peakPct: num(w["peak_pct"]), entry: date(w["entry_ts"]),
                              exit: date(w["exit_ts"]), testPct: num(w["test_pct"]))
            }
        )
    }

    static func scoreboard(_ s: JSONObject) -> Scoreboard {
        Scoreboard(
            todayClosed: num(s["today_closed_usd"]), todayClosedN: num(s["today_closed_n"]),
            todayWon: num(s["today_won"]), todayLost: num(s["today_lost"]),
            todayWonUsd: num(s["today_won_usd"]), todayLostUsd: num(s["today_lost_usd"]),
            openPnl: num(s["open_pnl_usd"]), openN: num(s["open_n"]),
            bestSymbol: str(s["best_symbol"]), bestUsd: num(s["best_usd"]),
            worstSymbol: str(s["worst_symbol"]), worstUsd: num(s["worst_usd"]),
            sinceLabel: str(s["since_label"]), sinceTs: date(s["since_ts"]), sinceTarget: num(s["since_target"]),
            sinceUsd: num(s["since_usd"]), sinceN: num(s["since_n"]),
            allTimeUsd: num(s["alltime_usd"]), putUsd: num(s["put_usd"]),
            wfN: num(s["wf_n"]), wfUsd: num(s["wf_usd"]),
            picksN: num(s["picks_n"]), picksUp50: num(s["picks_up50"]), picksUp5x: num(s["picks_up5x"]),
            lossStopOn: bool(s["loss_stop_on"]) ?? false, lossStopPct: num(s["loss_stop_pct"]),
            realOn: bool(s["real_on"]), realGateAvg: num(s["real_gate_avg"]), keepOn: bool(s["keep_on"])
        )
    }

    static func paper(_ e: JSONObject) -> PaperAccount {
        PaperAccount(
            strategy: str(e["strategy"]),
            bankroll: num(e["bankroll_usd"]),
            pnl: num(e["pnl_usd"]),
            trades: num(e["trades"]),
            wins: num(e["wins"]),
            open: num(e["open"]),
            sizePct: num(e["size_pct"]),
            maxOpen: num(e["max_open"]),
            lastRun: date(e["last_run"]),
            paperSameTrades: num(e["paper_pnl_same_trades"]),
            realSameTrades: num(e["pnl_on_paired"]),
            twin: bool(e["twin"]) ?? false,
            since: date(e["since_ts"]),
            liveTradesSince: num(e["live_trades_since"]),
            livePnlSince: num(e["live_pnl_since"])
        )
    }

    static func live(_ e: JSONObject) -> LiveAccount {
        LiveAccount(
            armed: bool(e["armed"]) ?? false,
            deposit: num(e["deposit_usd"]),
            walletUsd: num(e["wallet_usd"]),
            walletAddress: str(e["wallet_address"]),
            solUsd: num(e["sol_usd"]),
            trades: num(e["trades"]),
            wins: num(e["wins"]),
            open: num(e["open"]),
            pnl: num(e["pnl_usd"]),
            risked: num(e["risked_usd"])
        )
    }

    static func execTrade(_ t: JSONObject) -> ExecTrade {
        ExecTrade(
            id: str(t["id"]) ?? UUID().uuidString,
            symbol: str(t["symbol"]) ?? String((str(t["mint"]) ?? "?").prefix(6)),
            status: str(t["status"]) ?? "",
            size: num(t["size_usd"]),
            pnl: num(t["pnl_usd"]),
            paperPnl: num(t["paper_pnl_usd"]),
            buyTs: date(t["buy_ts"]),
            sellTs: date(t["sell_ts"]),
            exitReason: str(t["exit_reason"]),
            risk: int(t["risk_flags"]),
            riskList: strings(t["risk_list"]),
            afterPeakPct: num(t["after_peak_pct"]),
            after1hPct: num(t["after_1h_pct"]),
            nowPct: num(t["now_pct"]),
            holdLimitMin: num(t["hold_limit_min"]),
            strategy: str(t["strategy"]),
            heldUsd: num(t["held_usd"]),
            takenBackUsd: num(t["taken_back_usd"]),
            halfTs: date(t["half_ts"])
        )
    }
}

extension Feed {
    /// Trades shown in lists: buys that never went through (failed) or were skipped move no money, so they are hidden.
    /// "stuck" (bought but can't sell) stays visible.
    static let hiddenStatuses: Set<String> = ["failed", "skipped"]
    var shownLiveTrades: [ExecTrade] { liveTrades.filter { !Feed.hiddenStatuses.contains($0.status) } }
    var shownPaperTrades: [ExecTrade] { paperTrades.filter { !Feed.hiddenStatuses.contains($0.status) } }

    /// Strategy display name from the feed, falling back to the id.
    func strategyName(_ id: String?) -> String {
        guard let id else { return "—" }
        return strategies.first { $0.id == id }?.name ?? id
    }

    /// Paper-account balance after each closed trade, oldest first, starting at the bankroll.
    var balanceSeries: [(date: Date, balance: Double)] {
        guard let start = paper?.bankroll else { return [] }
        let closed = paperTrades
            .filter { $0.status == "closed" && $0.sellTs != nil && $0.pnl != nil }
            .sorted { ($0.sellTs ?? .distantPast) < ($1.sellTs ?? .distantPast) }
        var bal = start
        var out: [(Date, Double)] = []
        if let first = closed.first?.sellTs { out.append((first.addingTimeInterval(-60), start)) }
        for t in closed {
            bal += t.pnl ?? 0
            out.append((t.sellTs ?? Date(), bal))
        }
        return out.map { (date: $0.0, balance: $0.1) }
    }
}

extension Feed {
    /// Stand-in content drawn redacted (grey bars) while the very first load is in flight.
    static let placeholder: Feed = {
        let t = (0..<5).map { i in
            ExecTrade(id: "p\(i)", symbol: "Loading", status: "closed", size: 100, pnl: 1.23, paperPnl: nil,
                      buyTs: Date(), sellTs: Date(), exitReason: "trailing stop")
        }
        return Feed(
            generated: Date(),
            overview: Overview(solUsd: 70, graduations: 900, ticks10m: 10, lastTick: Date(), safetyChecked: nil, safetyPassed: nil),
            paper: PaperAccount(strategy: "momentum_trail_vol", bankroll: 500, pnl: 40, trades: 34, wins: 14, open: 1,
                                sizePct: 0.2, maxOpen: 10, lastRun: Date(), paperSameTrades: 80, realSameTrades: 40),
            paperTrades: t,
            live: LiveAccount(armed: true, deposit: 10, walletUsd: 10, walletAddress: "loading", solUsd: 70,
                              trades: 0, wins: 0, open: 0, pnl: 0),
            liveTrades: [],
            strategies: [Strategy(id: "momentum_trail_vol", name: "Momentum trail", desc: "Loading strategy", trades: 20,
                                  winRate: 40, totalPnl: 10, avgPnl: 0.5, ciLow: -1, ciHigh: 2, active: true, focus: true)],
            open: [], trades: [], movers: []
        )
    }()
}
