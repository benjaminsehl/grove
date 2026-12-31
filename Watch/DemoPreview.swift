import SwiftUI

/// Shows a screen with the demo house.
struct DemoPreview: ViewModifier {
    @State private var store = HouseStore(service: DemoHouseService())

    func body(content: Content) -> some View {
        content
            .environment(store)
            .modifier(FollowHouse(store: store))
            .tint(.glow)
    }
}
