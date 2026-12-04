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
    static let gain = Color(red: 0.07, green: 0.58, blue: 0.39)
    static let loss = Color(red: 0.84, green: 0.33, blue: 0.16)

    /// Green for gains, orange-red for losses, secondary for zero/missing.
    static func tone(_ v: Double?) -> Color {
        guard let v, v != 0 else { return .secondary }
        return v > 0 ? .gain : .loss
    }
}

/// Each strategy keeps one fixed color.
enum StrategyColor {
    private static let palette: [String: Color] = [
        "momentum_trail": .blue,
        "momentum_trail_vol": .green,
        "momentum_trail_h150": .purple,
        "momentum_trail35": .orange,
        "momentum_5m": .teal,
        "momentum_trail_raw": .indigo,
        "momentum_5m_raw": .cyan,
        "momentum_guard_raw": .brown,
        "control_all": .gray,
    ]
    static func of(_ id: String) -> Color {
        if let c = palette[id] { return c }
        let all: [Color] = [.pink, .mint, .yellow, .red, .teal, .indigo]
        let h = id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return all[h % all.count]
    }
}

/// Banking palette: deep green for real money, quiet greys for practice money.
enum Theme {
    static let brand = Color(red: 0.059, green: 0.239, blue: 0.180)      // #0F3D2E
    static let brandHi = Color(red: 0.078, green: 0.353, blue: 0.259)    // #145A42
    static let mint = Color(red: 0.498, green: 0.878, blue: 0.682)       // #7FE0AE (on dark green)
    static let night = Color(red: 0.067, green: 0.071, blue: 0.078)     // #111214: Home header while not in profit
    static let lossOnDark = Color(red: 1.0, green: 0.478, blue: 0.431)   // #FF7A6E: losses on the dark header
    static let ground = Color(.systemGroupedBackground)
    static let card = Color(.secondarySystemGroupedBackground)
    static let chip = Color(.tertiarySystemGroupedBackground)
}
