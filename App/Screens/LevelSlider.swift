import SwiftUI

/// Brightness or volume. Follows the finger while dragging, and passes the level on once the finger lifts.
/// `onMove` hears every step before that.
struct LevelSlider: View {
    let name: String
    let level: Double
    var onMove: (Double) -> Void = { _ in }
    let onChange: (Double) -> Void
    @State private var draft: Double?

    var body: some View {
        Slider(value: Binding { draft ?? level } set: { move(to: $0) }) {
            Text(name)
        } onEditingChanged: { isEditing in
            guard !isEditing, let draft else { return }
            self.draft = nil
            onChange(draft)
        }
    }

    private func move(to level: Double) {
        draft = level
        onMove(level)
    }
}
