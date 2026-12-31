import SwiftUI

/// Everything that can be added by hand. What the house already has comes first, and the rest is there to search.
struct KindsView: View {
    @Environment(Devices.self) private var devices
    @Environment(\.dismiss) private var dismiss
    @State private var kinds: [DeviceKind] = []
    @State private var problem: String?
    @State private var words = ""

    var body: some View {
        NavigationStack {
            List(shown, rowContent: row)
            .overlay {
                if let problem {
                    ContentUnavailableView(problem, systemImage: "wifi.slash")
                } else if kinds.isEmpty {
                    ProgressView()
                }
            }
            .searchable(text: $words, placement: .navigationBarDrawer(displayMode: .always))
            .navigationTitle("Add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task { await load() }
        }
    }

    @ViewBuilder
    private func row(_ kind: DeviceKind) -> some View {
        if kind.isMatter, MatterSheet.isSupported {
            Button(kind.name) { Task { await addMatter() } }.tint(.primary)
        } else {
            NavigationLink(kind.name) { SetupView(start: .add(kind: kind.id), title: kind.name) { dismiss() } }
        }
    }

    private var shown: [DeviceKind] {
        guard words.isEmpty else { return kinds.filter { $0.name.localizedStandardContains(words) } }
        return kinds.isEmpty ? [] : [.homeKit] + kinds.filter { $0.isUsed && $0.id != DeviceKind.homeKit.id }
    }

    private func addMatter() async {
        guard await MatterSheet.add() else { return }
        await devices.setupEnded()
        dismiss()
    }

    private func load() async {
        do {
            kinds = try await devices.service.kinds()
        } catch {
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }
}

#Preview {
    KindsView().modifier(DemoPreview())
}
