import SwiftUI

/// The ways a setup can go on.
struct SetupMenu: View {
    let progress: SetupProgress
    let choices: [SetupStep.Choice]
    let note: String?

    var body: some View {
        List {
            Section {
                ForEach(choices, content: button)
            } header: {
                SetupNote(text: note)
            }
        }
        .disabled(progress.isWorking)
    }

    private func button(for choice: SetupStep.Choice) -> some View {
        Button(choice.name) { Task { await progress.choose(choice) } }
    }
}
