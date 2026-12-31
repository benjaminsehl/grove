import SwiftUI

/// Changes the words that find playlists for a space.
struct SpaceEditor: View {
    /// Needs its own identity, because two tastes can read the same while they are typed.
    private struct Taste: Identifiable {
        let id = UUID()
        var text: String
    }

    let space: MusicSpace
    @State private var tastes: [Taste]
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var problem: String?
    @FocusState private var typing: Taste.ID?

    init(space: MusicSpace) {
        self.space = space
        _tastes = State(initialValue: space.tastes.map { Taste(text: $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach($tastes) { $taste in
                        TextField("Such as Jazz", text: $taste.text).focused($typing, equals: taste.id)
                    }
                        .onDelete { tastes.remove(atOffsets: $0) }
                        .onMove { tastes.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add", systemImage: "plus", action: add)
                }
                .listRowBackground(Color.card)
                if let problem { Text(problem).foregroundStyle(.red).listRowBackground(Color.card) }
            }
            .scrollContentBackground(.hidden)
            .background(.backdrop)
            .navigationTitle(space.kind.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { SaveButtons(canSave: !changed.tastes.isEmpty) { await save() } }
        }
    }

    private var changed: MusicSpace { MusicSpace(kind: space.kind, tastes: MusicSpace.tidy(tastes.map(\.text))) }

    private func add() {
        let taste = Taste(text: "")
        tastes.append(taste)
        typing = taste.id
    }

    private func save() async {
        do {
            try await store.shelf.change { $0.save(changed) }
            dismiss()
        } catch {
            problem = "Couldn’t save it. \(error.localizedDescription)"
        }
    }
}

#Preview {
    SpaceEditor(space: MusicSpace(.office))
        .modifier(DemoPreview())
}
