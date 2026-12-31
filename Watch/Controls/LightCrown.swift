import SwiftUI

/// Dims lights with the Crown. They follow along while it turns.
struct LightCrown<Content: View>: View {
    let lights: [Light]
    let level: Double
    @ViewBuilder let content: (Double) -> Content
    @Environment(HouseStore.self) private var store
    @State private var drag: LightDrag?

    var body: some View {
        CrownValue(level: level, step: 0.05, onMove: move, onChange: { _ in end() }, content: content)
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
