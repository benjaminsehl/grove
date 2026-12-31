import SwiftUI

/// Sets a nap right, removes it, or adds one that wasn't found. One that still goes on can only be removed.
struct NapEditor: View {
    let camera: Camera.ID
    /// Nil for a new one.
    let nap: Nap?
    let onChange: () async -> Void
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var asleep: Date
    @State private var woke: Date
    @State private var isSaving = false
    @State private var problem: String?

    init(camera: Camera.ID, nap: Nap, onChange: @escaping () async -> Void) {
        self.camera = camera
        self.nap = nap
        self.onChange = onChange
        _asleep = State(initialValue: nap.asleep)
        _woke = State(initialValue: nap.woke ?? .now)
    }

    /// For a nap that wasn't found.
    init(camera: Camera.ID, day: NapDay, onChange: @escaping () async -> Void) {
        self.camera = camera
        nap = nil
        self.onChange = onChange
        let end = min(.now, day.time.start + 7 * 3600)
        _asleep = State(initialValue: end - 3600)
        _woke = State(initialValue: end)
    }

    private var hasEnded: Bool { nap == nil || nap?.woke != nil }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if hasEnded {
                    VStack(spacing: 12) {
                        DatePicker("Asleep", selection: $asleep, displayedComponents: .hourAndMinute)
                        DatePicker("Awake", selection: $woke, displayedComponents: .hourAndMinute)
                    }
                    .font(.body.weight(.semibold))
                    .padding(16)
                    .cardBackground()
                }
                if let problem { Text(problem).foregroundStyle(.secondary) }
                if nap != nil { Button("Remove nap", role: .destructive) { save(nil) }.frame(minHeight: 56) }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .disabled(isSaving)
            .background(.backdrop)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if hasEnded {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save(DateInterval(start: asleep, end: woke)) }
                            .disabled(isSaving || asleep >= woke || woke > .now)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func save(_ time: DateInterval?) {
        isSaving = true
        Task {
            do {
                try await store.history.correct(nap, on: camera, to: time)
                await onChange()
                dismiss()
            } catch {
                problem = error.localizedDescription
                isSaving = false
            }
        }
    }
}
