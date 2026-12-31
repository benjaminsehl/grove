import SwiftUI

/// Keeps the Lock Screen and the Dynamic Island up to date with the house while the app is open.
struct ShowsPlaying: ViewModifier {
    let store: HouseStore
    /// A pretend house stays in the app.
    let isReal: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content.background { PlayingFollower(store: store, isReal: isReal) }
        } else {
            content
        }
    }
}

@available(iOS 27.0, *)
private struct PlayingFollower: View {
    let store: HouseStore
    let isReal: Bool
    @State private var publisher = PlayingPublisher()

    var body: some View {
        // Until the house answers, what is known may be old.
        let isLive = store.status == .live
        let card = isLive && isReal ? store.house.flatMap(PlayingCard.init) : nil
        Color.clear
            .onChange(of: card, initial: true) { if isLive || !isReal { publisher.show(card) } }
            .onChange(of: isLive) { if isLive { publisher.show(card) } }
            .accessibilityHidden(true)
    }
}
