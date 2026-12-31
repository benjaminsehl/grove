import SwiftUI

/// The brightness of one or more lights, which follow the finger while it moves.
struct LightSlider: View {
    let name: String
    let lights: [Light]
    let level: Double
    @Environment(HouseStore.self) private var store
    @State private var drag: LightDrag?

    var body: some View {
        LevelSlider(name: name, level: level, onMove: { move(to: $0) }) {
            move(to: $0)
            end()
        }
        .onDisappear(perform: end)
    }

    private func move(to level: Double) {
        let drag = drag ?? LightDrag(lights, in: store)
        self.drag = drag
        drag.move(to: level)
    }

    private func end() {
        drag?.end()
        drag = nil
    }
}
