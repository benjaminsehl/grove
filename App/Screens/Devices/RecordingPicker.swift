import SwiftUI

/// Chooses how much of a camera is recorded. Shows nothing for a camera that the recorder doesn't have.
struct RecordingPicker: View {
    let camera: Camera.ID
    @Environment(HouseStore.self) private var store
    @Environment(Devices.self) private var devices
    /// What was chosen, until the recorder does it.
    @State private var chosen: RecordingMode?

    var body: some View {
        if let mode = chosen ?? store.history.recordings.modes[camera] {
            Picker("Record", selection: Binding { mode } set: { choose($0) }) {
                ForEach(RecordingMode.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .disabled(chosen != nil)
        }
    }

    private func choose(_ mode: RecordingMode) {
        guard chosen == nil, mode != store.history.recordings.modes[camera] else { return }
        chosen = mode
        devices.problem = nil
        Task {
            do { try await store.history.record(camera, as: mode) } catch { devices.problem = error.localizedDescription }
            chosen = nil
        }
    }
}
