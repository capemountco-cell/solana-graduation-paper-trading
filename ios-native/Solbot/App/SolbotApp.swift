import SwiftUI
import UIKit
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
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
                .task { store.start(); LiveActivityController.shared.foreground(store.feed) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        store.start()
                        LiveActivityController.shared.foreground(store.feed)
                    } else if phase == .background { store.stop(); Notifier.scheduleBackground() }
                }
        }
    }
}

enum AppTab: Hashable, CaseIterable { case home, activity, lab, cashOut }

/// Ember layout: four pages behind a floating bottom nav pill (Overview · Activity · Lab · Cash out).
/// Each page keeps its scroll position while you switch.
struct RootView: View {
    @State private var tab: AppTab = .home
    @State private var searchFocus = false

    init() {}

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.ground.ignoresSafeArea()
            TabView(selection: $tab) {
                HomeView(tab: $tab, onSearch: { searchFocus = true; tab = .activity })
                    .tag(AppTab.home).toolbar(.hidden, for: .tabBar)
                ActivityView(focusSearch: $searchFocus)
                    .tag(AppTab.activity).toolbar(.hidden, for: .tabBar)
                StrategiesView()
                    .tag(AppTab.lab).toolbar(.hidden, for: .tabBar)
                CashOutView()
                    .tag(AppTab.cashOut).toolbar(.hidden, for: .tabBar)
            }
            BottomNav(tab: $tab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// The floating nav pill: four equal cells, the current one on a lighter rounded square.
private struct BottomNav: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 4) {
            item(.home, "Overview", "square.grid.2x2", "square.grid.2x2.fill")
            item(.activity, "Activity", "list.bullet", "list.bullet")
            item(.lab, "Lab", "square.3.layers.3d", "square.3.layers.3d")
            item(.cashOut, "Cash out", "arrow.up", "arrow.up")
        }
        .padding(6)
        .frame(height: 64)
        .background(Color(hex: 0x18181A).opacity(0.92), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.borderHi, lineWidth: 1))
        .shadow(color: .black.opacity(0.6), radius: 20, y: 12)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func item(_ t: AppTab, _ title: String, _ icon: String, _ iconOn: String) -> some View {
        let on = tab == t
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.snappy(duration: 0.25)) { tab = t }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: on ? iconOn : icon).font(.system(size: 17, weight: on ? .semibold : .regular))
                Text(title).font(.system(size: 11))
            }
            .foregroundStyle(on ? Color(hex: 0xF3F2EF) : Theme.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(on ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
