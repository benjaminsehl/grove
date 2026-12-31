import SwiftUI

/// The parts of the app. Notices show above whichever one is open.
struct MainTabs: View {
    @Environment(HouseStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var chosen = AppTab.home
    @State private var floors = FloorChoice()
    /// How often each tab was tapped while it was already open.
    @State private var returns: [AppTab: Int] = [:]

    var body: some View {
        TabView(selection: $chosen) {
            ForEach(tabs) { tab in
                Tab(tab.name, systemImage: tab.symbol, value: tab) {
                    tab.screen
                        .environment(\.tabReturns, returns[tab, default: 0])
                        // The system's bar can't animate its icons, so `TabBar` takes its place.
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
        }
        .overlay {
            TabBar(tabs: tabs, chosen: $chosen) { returns[chosen, default: 0] += 1 }
                .frame(maxHeight: .infinity, alignment: .bottom)
                // Stays behind the keyboard instead of riding up on it.
                .ignoresSafeArea(.keyboard)
        }
        .onChange(of: tabs) { if !tabs.contains(chosen) { chosen = .home } }
        .modifier(CounterMode())
        .modifier(HouseLighting(house: store.house))
        .environment(floors)
        .onChange(of: scenePhase == .background) { _, isAway in
            if isAway { floors.leave() } else { floors.comeBack() }
        }
        .overlay(alignment: .top) { NoticeView() }
    }

    /// Cameras comes by itself once Home Assistant has one.
    private var tabs: [AppTab] {
        let hasCameras = store.house?.cameras.isEmpty == false
        return AppTab.allCases.filter { $0 != .cameras || hasCameras }
    }
}

#Preview {
    MainTabs()
        .modifier(DemoPreview())
}
