import SwiftUI

/// Keeps the store connected while the app is on screen.
struct FollowHouse: ViewModifier {
    private struct Key: Equatable {
        let store: ObjectIdentifier
        let isVisible: Bool
    }

    let store: HouseStore
    /// Runs after the app leaves the screen, once the last known house is saved.
    var onLeave: () -> Void = {}
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let isVisible = scenePhase != .background
        content.task(id: Key(store: ObjectIdentifier(store), isVisible: isVisible)) {
            guard isVisible else { return }
            await store.run()
            onLeave()
        }
    }
}
