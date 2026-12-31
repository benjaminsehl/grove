import SwiftUI

/// Cancel and Save, for a sheet that changes something.
struct SaveButtons: ToolbarContent {
    let canSave: Bool
    let onSave: () async -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") { Task { await onSave() } }.disabled(!canSave)
        }
    }
}
