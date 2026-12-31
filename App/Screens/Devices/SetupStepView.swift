import SwiftUI

struct SetupStepView: View {
    let progress: SetupProgress

    var body: some View {
        if let step = progress.step {
            content(of: step)
        } else if let problem = progress.problem {
            ContentUnavailableView {
                Text(problem)
            } actions: {
                Button("Try again") { Task { await progress.begin() } }
            }
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private func content(of step: SetupStep) -> some View {
        switch step.content {
        case .form(let form):
            if step.isHomeKitCode {
                HomeKitCodeView(progress: progress)
            } else {
                SetupFormView(progress: progress, form: form, note: step.note)
            }
        case .menu(let choices):
            SetupMenu(progress: progress, choices: choices, note: step.note)
        case .web(let page):
            WebSignIn(page: page)
        case .busy, .done:
            VStack(spacing: 16) {
                ProgressView()
                SetupNote(text: step.note)
            }
            .padding()
        case .known(let reason), .stopped(let reason):
            ContentUnavailableView { SetupNote(text: reason) }
        }
    }
}
