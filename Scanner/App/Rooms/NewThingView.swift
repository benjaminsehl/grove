import SwiftUI

/// Adds something to the room's list.
struct NewThingView: View {
    let room: RoomFile
    @State private var name = ""
    @State private var kind = ThingKind.furniture
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView { form }
            .background(.backdrop)
            .navigationTitle("Add something")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: add) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var form: some View {
        VStack(spacing: 16) {
            TextField("Name, such as reading chair", text: $name)
                .padding(16)
                .cardBackground()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                ForEach(ThingKind.allCases, id: \.self) { choice($0) }
            }
        }
        .padding()
    }

    private func choice(_ item: ThingKind) -> some View {
        Button { kind = item } label: {
            VStack(spacing: 8) {
                Image(systemName: item.symbol).font(.title2).frame(height: 28)
                Text(item.name).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(kind == item ? .black : .primary)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(kind == item ? .glow : .card, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(kind == item ? .isSelected : [])
    }

    private func add() {
        let typed = name.trimmingCharacters(in: .whitespaces)
        _ = room.details.add(typed.isEmpty ? kind.name : typed, kind: kind)
        dismiss()
    }
}
