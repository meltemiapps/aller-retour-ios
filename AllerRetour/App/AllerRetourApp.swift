import SwiftUI

@main
struct AllerRetourApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .onAppear { Reminders.reschedule(store.state) }
        }
        #if os(macOS)
        .defaultSize(width: 1200, height: 820)
        #endif
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var store = store
        TabView(selection: $store.tab) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Tab(t.title, systemImage: t.icon, value: t) {
                    NavigationStack { screen(for: t) }
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Theme.accent(scheme))
        .sheet(isPresented: $store.showAbout) { AboutView().environment(store) }
    }

    @ViewBuilder private func screen(for t: AppTab) -> some View {
        switch t {
        case .today: TodayView()
        case .plan: PlanView()
        case .money: MoneyView()
        case .safety: SafetyView()
        case .guide: GuideView()
        case .kit: KitView()
        }
    }
}
