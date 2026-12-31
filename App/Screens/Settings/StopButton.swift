import SwiftUI

/// Ends something, after asking once more.
struct StopButton: View {
    let name: String
    let question: String
    let action: () async -> Void
    @State private var isAsking = false
    @State private var isStopping = false

    var body: some View {
        SettingsCard {
            Button { isAsking = true } label: {
                SettingsRow(name: name, opensPage: false).foregroundStyle(.red)
            }
            .disabled(isStopping)
            .confirmationDialog(question, isPresented: $isAsking, titleVisibility: .visible) {
                Button(name, role: .destructive) {
                    isStopping = true
                    Task {
                        await action()
                        isStopping = false
                    }
                }
            }
        }
    }
}
