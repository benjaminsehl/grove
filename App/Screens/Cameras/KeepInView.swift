import SwiftUI

/// Brings a recorded picture closer around whoever is in it, and moves along with them.
struct KeepInView: ViewModifier {
    static let key = "keepsPeopleInView"

    let camera: Camera.ID
    @Environment(HouseStore.self) private var store
    @AppStorage(Self.key) private var isOn = false
    @State private var size = CGSize.zero
    private let video = PastVideo.shared

    func body(content: Content) -> some View {
        let closeUp = closeUp
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(closeUp.scale)
            .offset(closeUp.offset(in: size))
            .animation(video.isScrubbing ? nil : .smooth(duration: 1), value: closeUp)
            .clipped()
    }

    private var closeUp: CloseUp {
        guard isOn, let position = video.position else { return CloseUp() }
        let person = store.history.recordings.events(on: camera).filter { $0.kind == .person }.event(at: position)
        return person.flatMap { CloseUp(of: $0.path, at: position) } ?? CloseUp()
    }
}
