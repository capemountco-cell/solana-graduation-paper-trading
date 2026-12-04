import SwiftUI

@main
struct SolbotApp: App {
    @StateObject private var store = FeedStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onAppear { store.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.start() } else if phase == .background { store.stop() }
                }
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            AccountView()
                .tabItem { Label("Account", systemImage: "chart.line.uptrend.xyaxis") }
            LiveView()
                .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
            StrategiesView()
                .tabItem { Label("Strategies", systemImage: "list.number") }
            CashOutView()
                .tabItem { Label("Cash out", systemImage: "wallet.pass") }
        }
    }
}
