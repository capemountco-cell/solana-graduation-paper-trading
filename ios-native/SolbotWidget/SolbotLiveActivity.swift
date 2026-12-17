import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen banner + Dynamic Island for the Live Activity the app starts and keeps updated.
struct SolbotLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SolbotActivityAttributes.self) { ctx in
            LockScreenActivity(s: ctx.state)
                .activityBackgroundTint(Color.black)
                .activitySystemActionForegroundColor(Color.white)
        } dynamicIsland: { ctx in
            let s = ctx.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.paperMode == true ? "Test account" : "Worth now").font(.caption2).foregroundStyle(Color(white: 0.85))
                        Text(Fmt.usd(s.worth)).font(.system(size: 18, weight: .semibold)).monospacedDigit()
                            .foregroundStyle(Color.white).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Today · \(s.tradesText)").font(.caption2).foregroundStyle(Color(white: 0.85)).lineLimit(1)
                        Text(Fmt.money(s.todayPnl)).font(.system(size: 18, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.toneBright(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("\(s.openTrades) open").foregroundStyle(Color.white)
                        Spacer(minLength: 4)
                        if let sym = s.lastSymbol {
                            Text(sym).foregroundStyle(Color(white: 0.85)).lineLimit(1)
                            Text(s.lastText ?? "").foregroundStyle(Color.toneBright(s.lastValue)).lineLimit(1)
                        }
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: s.todayPnl < 0 ? "chart.line.downtrend.xyaxis" : "chart.line.uptrend.xyaxis")
                    .foregroundStyle(Color.toneBright(s.todayPnl))
            } compactTrailing: {
                Text(Fmt.money(s.todayPnl, digits: s.todayPnl.magnitude >= 100 ? 0 : 2))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.toneBright(s.todayPnl))
                    .lineLimit(1).minimumScaleFactor(0.7)
            } minimal: {
                Circle().fill(s.todayPnl < 0 ? Color.lossBright : (s.todayPnl > 0 ? Color.gainBright : Color(white: 0.6)))
                    .frame(width: 10, height: 10)
            }
            .keylineTint(Color.toneBright(s.todayPnl))
        }
    }
}

private struct LockScreenActivity: View {
    var s: SolbotSnapshot

    private let soft = Color(white: 0.85)
    private var paper: Bool { s.paperMode == true }
    private var chip: (text: String, bg: Color, fg: Color) {
        if paper { return ("PAPER TEST · REAL PRICES", Color(hex: 0xF5C04A), Color(hex: 0x1A1406)) }
        switch s.realOn {
        case .some(true): return ("REAL MONEY · TODAY", Color.gainBright, Color(hex: 0x08170E))
        case .some(false): return ("PAPER ONLY · TODAY", Color(hex: 0xF5C04A), Color(hex: 0x1A1406))
        case .none: return ("TODAY", Color(hex: 0x2C2C2E), Color.white)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(chip.text).font(.system(size: 12, weight: .heavy)).kerning(0.5)
                    .foregroundStyle(chip.fg)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(chip.bg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Spacer(minLength: 8)
                Text(s.wonLostText).font(.system(size: 13)).foregroundStyle(soft).lineLimit(1)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(paper ? "Test account today" : "Today if sold now").font(.system(size: 13)).foregroundStyle(soft)
                    Text(Fmt.money(s.todayPnl)).font(.system(size: 44, weight: .heavy)).monospacedDigit()
                        .foregroundStyle(s.todayPnl == 0 ? Color.white : Color.toneBright(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.5)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(paper ? "Test worth" : "Worth now").font(.system(size: 13)).foregroundStyle(soft)
                    Text(Fmt.usd(s.worth)).font(.system(size: 28, weight: .heavy)).monospacedDigit()
                        .foregroundStyle(Color.white).lineLimit(1).minimumScaleFactor(0.5)
                }
            }
            .padding(.top, 2)
            HStack {
                Text(bottomLeft).font(.system(size: 13)).foregroundStyle(soft).lineLimit(1)
                Spacer(minLength: 8)
                Text("updated \(SolbotSnapshot.time(s.updatedAt))").font(.system(size: 13)).foregroundStyle(soft)
            }
            .padding(.top, 2)
            if paper, let best = s.bestText {
                Text(best).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gainBright).lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if s.openTrades > 0, !paper {
                if s.keepOn == true {
                    Label("Kept · holding up to 3 h", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.gainBright)
                        .padding(.top, 4)
                } else {
                    Button(intent: KeepCoinIntent()) {
                        HStack(spacing: 6) {
                            Image(systemName: "hand.raised.fill")
                            Text(s.openTrades == 1 ? "Keep this coin" : "Keep these coins")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0x1A1406))
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .background(Color(hex: 0xF5C04A), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .background(Color.black)
        .environment(\.colorScheme, .dark)
    }

    /// open coins first ("1 open · +62%"), else the latest trade ("Last: SPURDO −$0.55")
    private var bottomLeft: String {
        if s.openTrades > 0 {
            if let t = s.lastText, t.hasPrefix("open") {
                return "\(s.openTrades) open · " + t.replacingOccurrences(of: "open ", with: "")
            }
            return "\(s.openTrades) open"
        }
        if let sym = s.lastSymbol { return "Last: \(sym) \(s.lastText ?? "")" }
        return paper ? "No test trades yet today" : "No trades yet today"
    }
}
