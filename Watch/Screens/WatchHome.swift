import SwiftUI

/// The house, with every page one step behind it.
struct WatchHome: View {
    @Environment(HouseStore.self) private var store
    @State private var path: [WatchPage] = []

    var body: some View {
        if let house = store.house {
            NavigationStack(path: $path) {
                HousePage(house: house) { path.append($0) }
                    .navigationDestination(for: WatchPage.self) { $0.screen }
            }
            .overlay(alignment: .top) { NoticeView() }
        } else if store.status == .refused {
            message("Token refused", "Connect again in Grove on your iPhone.")
        } else if store.status == .offline {
            message("Can’t reach the house", "Check that your iPhone is nearby.")
        } else {
            ProgressView()
        }
    }

    private func message(_ title: String, _ detail: String) -> some View {
        ContentUnavailableView(title, systemImage: "iphone.slash", description: Text(detail))
    }
}

#Preview {
    WatchHome().modifier(DemoPreview())
}
