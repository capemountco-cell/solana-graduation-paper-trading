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
                        Text("Worth now").font(.caption2).foregroundStyle(Theme.sub)
                        Text(Fmt.usd(s.worth)).font(.system(size: 18, weight: .semibold)).monospacedDigit()
                            .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Today · \(s.tradesText)").font(.caption2).foregroundStyle(Theme.sub).lineLimit(1)
                        Text(Fmt.money(s.todayPnl)).font(.system(size: 18, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.tone(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("\(s.openTrades) open").foregroundStyle(Theme.text)
                        Text("·").foregroundStyle(Theme.faint)
                        Text("stop room \(Fmt.usd(s.lossRoom, digits: 0))").foregroundStyle(Theme.text)
                        Spacer(minLength: 4)
                        if let sym = s.lastSymbol {
                            Text(sym).foregroundStyle(Theme.sub).lineLimit(1)
                            Text(s.lastText ?? "").foregroundStyle(Color.tone(s.lastValue)).lineLimit(1)
                        }
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: s.todayPnl < 0 ? "chart.line.downtrend.xyaxis" : "chart.line.uptrend.xyaxis")
                    .foregroundStyle(Color.tone(s.todayPnl))
            } compactTrailing: {
                Text(Fmt.money(s.todayPnl, digits: s.todayPnl.magnitude >= 100 ? 0 : 2))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.tone(s.todayPnl))
                    .lineLimit(1).minimumScaleFactor(0.7)
            } minimal: {
                Circle().fill(s.todayPnl < 0 ? Color.loss : (s.todayPnl > 0 ? Color.gain : Theme.muted))
                    .frame(width: 10, height: 10)
            }
            .keylineTint(Color.tone(s.todayPnl))
        }
    }
}

private struct LockScreenActivity: View {
    var s: SolbotSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Circle().fill(s.todayPnl < 0 ? Color.loss : Color.gain).frame(width: 6, height: 6)
                        Text("Solbot · Worth now").font(.system(size: 12)).foregroundStyle(Theme.sub)
                    }
                    Text(Fmt.usd(s.worth)).font(.system(size: 26, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Today · \(s.tradesText)").font(.system(size: 12)).foregroundStyle(Theme.sub)
                    Text(Fmt.money(s.todayPnl)).font(.system(size: 22, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.tone(s.todayPnl)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            HStack(spacing: 6) {
                pill("Open", "\(s.openTrades)", Theme.text)
                pill("Loss stop room", Fmt.usd(s.lossRoom, digits: 0), Theme.text)
                if let sym = s.lastSymbol {
                    pill(sym, s.lastText ?? "", Color.tone(s.lastValue))
                }
            }
            Text("updated \(SolbotSnapshot.time(s.updatedAt))")
                .font(.system(size: 10, design: .monospaced)).foregroundStyle(Theme.faint)
        }
        .padding(16)
    }

    private func pill(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
            Text(value).font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }
}
