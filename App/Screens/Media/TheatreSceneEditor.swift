import SwiftUI

/// Chooses what a theatre scene turns on, the receiver's input, and how bright each light gets.
struct TheatreSceneEditor: View {
    @State private var scene: TheatreScene
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var problem: String?

    init(scene: TheatreScene) {
        _scene = State(initialValue: scene)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let theatre = store.house?.theatre { devices(theatre) }
                lights
                if let problem { Text(problem).foregroundStyle(.red).listRowBackground(Color.card) }
            }
            .scrollContentBackground(.hidden)
            .background(.backdrop)
            .navigationTitle(scene.kind.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SaveButtons(canSave: true) { await save() } }
        }
    }

    private var lights: some View {
        Section {
            ForEach(store.house?.theatreRoom?.lights ?? []) { light in
                LightChoice(light: light, level: $scene.lights[light.id])
            }
        } header: {
            Text("Lights")
        }
        .listRowBackground(Color.card)
    }

    private func devices(_ theatre: Theatre) -> some View {
        Section("What turns on") {
            Picker("Receiver input", selection: $scene.source) {
                Text("Leave as it is").tag(String?.none)
                ForEach(theatre.receiver.sources, id: \.self) { Text($0).tag(Optional($0)) }
            }
            if theatre.streamer != nil { Toggle("Apple TV", isOn: $scene.usesStreamer) }
            if theatre.projector != nil { Toggle("Projector", isOn: $scene.usesProjector) }
        }
        .listRowBackground(Color.card)
    }

    private func save() async {
        do {
            try await store.shelf.change { $0.save(scene) }
            dismiss()
        } catch {
            problem = "Couldn’t save it. \(error.localizedDescription)"
        }
    }
}

/// How bright a light gets, or that it is left alone.
private struct LightChoice: View {
    let light: Light
    /// Nil leaves it alone.
    @Binding var level: Double?

    var body: some View {
        VStack(spacing: 8) {
            Toggle(isOn: Binding { level != nil } set: { level = $0 ? 0 : nil }) {
                Text(light.name)
                Text(status)
            }
            if let level {
                LevelSlider(name: "\(light.name) brightness", level: level) { self.level = $0 }
            }
        }
    }

    private var status: String {
        guard let level else { return "Left alone" }
        return level < 0.01 ? "Turns off" : "Set to \(level.formatted(.percent.precision(.fractionLength(0))))"
    }
}

#Preview {
    TheatreSceneEditor(scene: TheatreScene(
        kind: .movie, source: "Apple TV", usesStreamer: true, usesProjector: true, lights: ["theatre.sconces": 0.1]
    ))
    .modifier(DemoPreview())
}
