import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen banner + Dynamic Island for the Live Activity the app starts and keeps updated.
struct SolbotLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SolbotActivityAttributes.self) { ctx in
            LockScreenActivity(s: ctx.state)
                .activityBackgroundTint(Theme.ground)
                .activitySystemActionForegroundColor(Theme.text)
        } dynamicIsland: { ctx in
            let s = ctx.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Worth now").font(.caption2).foregroundStyle(Color(white: 0.72))
                        Text(Fmt.usd(s.worth)).font(.system(size: 18, weight: .semibold)).monospacedDigit()
                            .foregroundStyle(Color.white).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Today · \(s.tradesText)").font(.caption2).foregroundStyle(Color(white: 0.72)).lineLimit(1)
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
                            Text(sym).foregroundStyle(Color(white: 0.72)).lineLimit(1)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle().fill(realColor(s.realOn)).frame(width: 7, height: 7)
                        Text("Solbot · Worth now").font(.system(size: 12)).foregroundStyle(Theme.sub)
                    }
                    Text(Fmt.usd(s.worth)).font(.system(size: 28, weight: .medium)).monospacedDigit()
                        .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Today · \(s.tradesText)").font(.system(size: 12)).foregroundStyle(Theme.sub)
                    Text(Fmt.money(s.todayPnl)).font(.system(size: 28, weight: .medium)).monospacedDigit()
                        .foregroundStyle(Color.tone(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            HStack(spacing: 8) {
                blackTile("Real money", s.realText, realColor(s.realOn))
                blackTile(s.lastSymbol ?? "Latest trade", s.lastText ?? Fmt.dash, Color.tone(s.lastValue))
            }
            Text("updated \(SolbotSnapshot.time(s.updatedAt)) · \(s.openTrades) open")
                .font(.system(size: 10, design: .monospaced)).foregroundStyle(Theme.faint)
        }
        .padding(16)
        .background(Theme.ground)
        .environment(\.colorScheme, .dark)
    }
}
