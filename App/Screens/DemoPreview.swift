import SwiftUI

/// Runs a preview on the demo house.
struct DemoPreview: ViewModifier {
    @State private var session = Session()
    @State private var spotify = SpotifyAccount(demo: .demo)
    @State private var store = HouseStore(service: DemoHouseService())
    @State private var presence = Presence()
    @State private var floors = FloorChoice()

    func body(content: Content) -> some View {
        content
            .environment(session)
            .environment(store)
            .environment(session.devices)
            .environment(floors)
            .environment(spotify)
            .environment(presence)
            .modifier(HouseLighting(house: store.house))
            .task { await store.run() }
            .tint(.ember)
    }
}
