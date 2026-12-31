import SwiftUI

/// Adds or changes something, a step at a time, in the way Home Assistant asks for it.
struct SetupView: View {
    private let title: String
    private let start: SetupStart
    private let onEnd: () -> Void
    @Environment(Devices.self) private var devices
    @State private var progress: SetupProgress?
    @State private var added: HomeDevice?

    init(start: SetupStart, title: String, onEnd: @escaping () -> Void) {
        self.start = start
        self.title = title
        self.onEnd = onEnd
    }

    var body: some View {
        Group {
            if let added {
                NewDeviceView(device: added, onEnd: onEnd)
            } else if let progress {
                SetupStepView(progress: progress)
                    .task(id: progress.step?.goesOnByItself) { await progress.keepUp() }
                    .task(id: progress.step?.isOver) { await finish(progress) }
                    .onDisappear { progress.cancel() }
                    .toolbar { if !isInList { cancel } }
            } else {
                // Something has to be on screen for the task below to start.
                ProgressView()
            }
        }
        .navigationTitle(added == nil ? title : "")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(added != nil)
        .task {
            guard progress == nil else { return }
            let progress = SetupProgress(start, service: devices.service)
            self.progress = progress
            await progress.begin()
        }
    }

    private var cancel: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onEnd) }
    }

    /// Whether it was picked from the list of kinds, so that there is a way back.
    private var isInList: Bool { if case .add = start { true } else { false } }

    private func finish(_ progress: SetupProgress) async {
        guard case .done = progress.step?.content else { return }
        let device = await progress.added()
        await devices.setupEnded()
        if let device { added = device } else { onEnd() }
    }
}

#Preview {
    NavigationStack { SetupView(start: .add(kind: "jvc_projector"), title: "JVC Projector") {} }
        .modifier(DemoPreview())
}
