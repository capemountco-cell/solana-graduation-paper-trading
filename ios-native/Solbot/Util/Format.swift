import Foundation
import SwiftUI

/// One number style everywhere: signed money/percent, thousands separators, "—" for missing values.
enum Fmt {
    static let dash = "—"
    private static let minus = "\u{2212}"

    private static func grouped(_ v: Double, digits: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        f.locale = Locale(identifier: "en_US")
        return f.string(from: NSNumber(value: abs(v))) ?? String(format: "%.\(digits)f", abs(v))
    }

    private static func sign(_ v: Double, _ body: String) -> String {
        if Double(body.replacingOccurrences(of: ",", with: "")) == 0 { return "" }
        return v > 0 ? "+" : minus
    }

    /// +$1.23 / −$4.56
    static func money(_ v: Double?, digits: Int = 2) -> String {
        guard let v else { return dash }
        let body = grouped(v, digits: digits)
        return "\(sign(v, body))$\(body)"
    }

    /// $1,234.56 (unsigned unless negative)
    static func usd(_ v: Double?, digits: Int = 2) -> String {
        guard let v else { return dash }
        return "\(v < 0 ? minus : "")$\(grouped(v, digits: digits))"
    }

    /// +12.3% / −4.5%
    static func pct(_ v: Double?, digits: Int = 1) -> String {
        guard let v else { return dash }
        let body = grouped(v, digits: digits)
        return "\(sign(v, body))\(body)%"
    }

    /// 41% (unsigned share)
    static func share(_ v: Double?, digits: Int = 0) -> String {
        guard let v else { return dash }
        return "\(grouped(v, digits: digits))%"
    }

    static func int(_ v: Double?) -> String {
        guard let v else { return dash }
        return grouped(v.rounded(), digits: 0)
    }

    /// SOL for a send field: rounded down to 4 decimals (never more than you have), zeros trimmed.
    static func sol(_ v: Double?) -> String? {
        guard let v, v > 0 else { return nil }
        var s = String(format: "%.4f", (v * 10_000).rounded(.down) / 10_000)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s
    }

    static func ago(_ d: Date?, now: Date = Date()) -> String {
        guard let d else { return dash }
        let s = max(0, Int(now.timeIntervalSince(d)))
        if s < 60 { return "\(s)s ago" }
        if s < 3600 { return "\(s / 60)m ago" }
        if s < 86400 { return "\(s / 3600)h ago" }
        return "\(s / 86400)d ago"
    }

    static func held(_ d: Date?, now: Date = Date()) -> String {
        guard let d else { return dash }
        let s = max(0, Int(now.timeIntervalSince(d)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    static func clock(_ d: Date?) -> String {
        guard let d else { return dash }
        let f = DateFormatter()
        f.dateFormat = "MMM d, h:mm a"
        return f.string(from: d)
    }
}

extension Color {
    /// hex like 0x5fd38f
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    // white theme (build 47): deep green / burnt orange, both 5:1+ on white and behind white text
    static let gain = Color(hex: 0x087A3B)
    static let loss = Color(hex: 0xC2410C)
    /// bright versions for black surfaces (widgets, Lock Screen, Dynamic Island)
    static let gainBright = Color(hex: 0x5EE08F)
    static let lossBright = Color(hex: 0xFF8A65)
    static func toneBright(_ v: Double?) -> Color {
        guard let v, v != 0 else { return Color(white: 0.85) }
        return v > 0 ? .gainBright : .lossBright
    }

    /// Green for gains, coral for losses, secondary for zero/missing.
    static func tone(_ v: Double?) -> Color {
        guard let v, v != 0 else { return .secondary }
        return v > 0 ? .gain : .loss
    }
}

/// Each strategy keeps one fixed color (Ember palette: glowing yellow / green / blue / pink / purple).
enum StrategyColor {
    static let yellow = Color(hex: 0xF2C94C)
    static let green = Color(hex: 0x5FD38F)
    static let blue = Color(hex: 0x6AA8FF)
    static let pink = Color(hex: 0xF07FB4)
    static let purple = Color(hex: 0xA78BFA)
    static let orange = Color(hex: 0xF2994A)
    static let teal = Color(hex: 0x56CCD2)
    private static let palette: [String: Color] = [
        "momentum_trail_vol": yellow,
        "momentum_trail": green,
        "momentum_trail35": blue,
        "momentum_trail_h150": pink,
        "pregrad": purple,
        "late_runner": orange,
        "momentum_5m": teal,
        "control_all": Color(hex: 0x8D8C88),
        // "Up 50% in 5 min" paper test (solbot-pump): lime, darker = longer hold
        "pump50_h5": Color(hex: 0xC6EC6A),
        "pump50_h10": Color(hex: 0x9CCB45),
        "pump50_h15": Color(hex: 0x74A52E),
    ]
    static func of(_ id: String) -> Color {
        if let c = palette[id] { return c }
        let all: [Color] = [green, blue, pink, purple, orange, teal]
        let h = id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return all[h % all.count]
    }
}

/// Black palette (build 41, user Dec 7: "go back to the black design"), keeping the new layout: near-black ground,
/// charcoal cards with hairline borders, warm off-white text; the primary pill is off-white with black text.
enum Theme {
    // white redesign (build 47, user Dec 13: "similar to Robinhood just in white"); every grey passes 4.5:1 on white
    static let ground = Color.white
    static let card = Color.white
    static let chip = Color(hex: 0xF2F3F5)
    static let border = Color(hex: 0xE8EAED)
    static let borderHi = Color(hex: 0xDADCE0)
    static let selected = Color(hex: 0x0B0B0C)
    static let onSelected = Color.white
    static let text = Color(hex: 0x0B0B0C)
    static let sub = Color(hex: 0x5F6368)
    static let muted = Color(hex: 0x666B70)
    static let faint = Color(hex: 0x70757A)
    static let line = Color(hex: 0xEEF0F2)
    static let teal = Color(hex: 0xDDEFF5)
    static let mintFill = Color(hex: 0xE3F6EA)
    static let roseFill = Color(hex: 0xFDECE5)
    static let blueFill = Color(hex: 0xE8EEFC)
    static let amberFill = Color(hex: 0xFCF3DC)
    /// accent for links, toggles, range buttons and the live dot
    static let accent = Color(hex: 0x087A3B)
    // older names kept so every screen reads one palette
    static let brand = selected
    static let brandHi = accent
    static let mint = Color.gain
    static let lossOnDark = Color.loss
    static let mono = Font.system(.caption, design: .monospaced)
}

/// Real-money rules the app shows (mirrors exec_config; the feed doesn't carry them).
enum LiveRules {
    /// real trading pauses itself once closed trades have lost this share of the money put in
    static let lossStopPct = 0.5
    static let liveStartHour = 11 // Pacific; paper trades midnight-11 AM
    /// the strategy real money follows, its family on Home, and its exits (exec_config, Dec 13).
    /// Dec 15: real money is off (user: "keep it off and let paper run"), so no strategy is marked as real.
    static let realStrategy = ""
    static let homeFamily = "pump50_"
    static let buyUsd = 1.0
}
