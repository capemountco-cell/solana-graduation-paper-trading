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
                .preferredColorScheme(.light)
                .task { store.start(); LiveActivityController.shared.foreground(store.feed) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        store.reopen() // fresh numbers on every open, no pull-to-refresh needed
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
            WhiteTabBar(tab: $tab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// Bottom nav (light redesign): a white floating bar of icon pills; the current page is a black rounded square.
private struct BottomNav: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 8) {
            item(.home, "Overview", "house", "house.fill")
            item(.activity, "Trades", "square.grid.2x2", "square.grid.2x2.fill")
            item(.lab, "Lab", "chart.bar", "chart.bar.fill")
            item(.cashOut, "Cash out", "creditcard", "creditcard.fill")
        }
        .padding(8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func item(_ t: AppTab, _ title: String, _ icon: String, _ iconOn: String) -> some View {
        let on = tab == t
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.snappy(duration: 0.25)) { tab = t }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: on ? iconOn : icon).font(.system(size: 17, weight: .medium))
                if on { Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1) }
            }
            .foregroundStyle(on ? Theme.onSelected : Theme.sub)
            .frame(maxWidth: on ? .infinity : 52, minHeight: 52)
            .background(on ? Theme.selected : Theme.chip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
