import SwiftUI

/// Whatever an integration asks for.
struct SetupFormView: View {
    let progress: SetupProgress
    let form: SetupStep.Form
    let note: String?

    var body: some View {
        Form {
            if canAnswer {
                fields
            } else {
                Text("This one has to be set up in Home Assistant.")
            }
        }
        .toolbar { if canAnswer { ToolbarItem(placement: .confirmationAction) { next } } }
    }

    @ViewBuilder
    private var fields: some View {
        Section {
            ForEach(form.fields.filter { !$0.isDetail && $0.kind != .unknown }, content: row)
        } header: {
            SetupNote(text: note)
        } footer: {
            if let problem = progress.problem ?? form.problems["base"] { Text(problem).foregroundStyle(.red) }
        }
        let details = form.fields.filter(\.isDetail)
        if !details.isEmpty {
            Section { DisclosureGroup("More") { ForEach(details, content: row) } }
        }
    }

    @ViewBuilder
    private var next: some View {
        if progress.isWorking {
            ProgressView()
        } else {
            Button("Next") { Task { await progress.send() } }.disabled(!progress.answers.isComplete(for: form.fields))
        }
    }

    /// Whether this app has a control for everything it needs.
    private var canAnswer: Bool { form.fields.allSatisfy { $0.kind != .unknown || !$0.isRequired || $0.value != nil } }

    private func row(_ field: SetupField) -> some View {
        VStack(alignment: .leading) {
            SetupFieldView(field: field, value: Binding { progress.answers[field] } set: { progress.answers[field] = $0 })
            if let problem = form.problems[field.id] ?? field.path.last.flatMap({ form.problems[$0] }) {
                Text(problem).font(.footnote).foregroundStyle(.red)
            }
        }
    }
}
