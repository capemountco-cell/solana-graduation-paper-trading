import SwiftUI

@main
struct SolbotApp: App {
    @StateObject private var store = FeedStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.brand)
                .task { store.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.start() } else if phase == .background { store.stop() }
                }
        }
    }
}

enum AppTab: Hashable { case home, activity, strategies, cashOut }

struct RootView: View {
    @State private var tab: AppTab = .home

    init() {}

    var body: some View {
        TabView(selection: $tab) {
            HomeView(tab: $tab)
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(AppTab.home)
            ActivityView()
                .tabItem { Label("Activity", systemImage: "list.bullet.rectangle") }
                .tag(AppTab.activity)
            StrategiesView()
                .tabItem { Label("Strategies", systemImage: "chart.bar.xaxis") }
                .tag(AppTab.strategies)
            CashOutView()
                .tabItem { Label("Cash out", systemImage: "arrow.up.circle") }
                .tag(AppTab.cashOut)
        }
    }
}
