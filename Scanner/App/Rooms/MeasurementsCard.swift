import SwiftUI

/// Tape measurements of the room.
struct MeasurementsCard: View {
    @Binding var measurements: [Measurement]
    @State private var isNaming = false
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tape measurements").font(.headline)
            ForEach($measurements) { $item in
                LengthRow(name: item.name, length: $item.length).contextMenu { removeButton(item) }
            }
            Button("Another measurement", systemImage: "plus") { isNaming = true }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
        }
        .padding(16)
        .cardBackground()
        .alert("What are you measuring?", isPresented: $isNaming) {
            TextField("Window wall, corner to corner", text: $name)
            Button("Cancel", role: .cancel) { name = "" }
            Button("Add", action: add)
        }
    }

    private func removeButton(_ item: Measurement) -> some View {
        Button("Remove", systemImage: "trash", role: .destructive) { measurements.removeAll { $0.id == item.id } }
    }

    private func add() {
        let typed = name.trimmingCharacters(in: .whitespaces)
        name = ""
        if !typed.isEmpty { measurements.append(Measurement(name: typed)) }
    }
}
