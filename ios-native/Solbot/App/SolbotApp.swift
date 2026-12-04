import SwiftUI
import UserNotifications

@main
struct SolbotApp: App {
    @StateObject private var store = FeedStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        Notifier.registerBackground()
        Notifier.requestPermission()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.brand)
                .task { store.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.start() } else if phase == .background { store.stop(); Notifier.scheduleBackground() }
                }
        }
    }
}

enum AppTab: Hashable { case activity, home, cashOut }

/// Three pages you can swipe between (Activity ← Home → Cash out) with a bottom bar; Home sits in the middle.
/// The Lab opens from the flask button on Home.
struct RootView: View {
    @State private var tab: AppTab = .home
    @State private var showLab = false

    init() {}

    var body: some View {
        TabView(selection: $tab) {
            ActivityView().tag(AppTab.activity)
            HomeView(tab: $tab, onLab: { showLab = true }).tag(AppTab.home)
            CashOutView().tag(AppTab.cashOut)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // page-style TabView otherwise leaves a plain white strip behind the status bar; each page's own
        // navigation bar / header colour now runs up to the top of the screen
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) { BottomBar(tab: $tab) }
        .sheet(isPresented: $showLab) {
            StrategiesView()
                .presentationDragIndicator(.visible)
        }
    }
}

private struct BottomBar: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 4) {
            item(.activity, "Activity", "list.bullet.rectangle")
            item(.home, "Home", "house.fill")
            item(.cashOut, "Cash out", "arrow.up.circle")
        }
        .padding(6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, 28)
        .padding(.bottom, 4)
    }

    private func item(_ t: AppTab, _ title: String, _ icon: String) -> some View {
        let on = tab == t
        return Button {
            withAnimation(.snappy) { tab = t }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                Text(title).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(on ? Theme.brand : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(on ? Theme.brand.opacity(0.12) : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
