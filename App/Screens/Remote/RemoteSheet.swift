import SwiftUI

/// The remote over the page it was opened from, with what is on and the power button.
struct RemoteSheet: View {
    @State private var id: MediaPlayer.ID
    @AppStorage("movieScreen") private var last = ""
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(id: MediaPlayer.ID) {
        _id = State(initialValue: id)
    }

    var body: some View {
        if let player = store.house?.players.first(where: { $0.id == id }) {
            VStack(spacing: 12) {
                header(player)
                RemoteView(player: player)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 8)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
            .presentationDragIndicator(.visible)
            .presentationBackground(.backdrop)
            .onChange(of: id, initial: true) { last = id }
        }
    }

    private func header(_ player: MediaPlayer) -> some View {
        HStack(spacing: 12) {
            button("Close", "chevron.down") { dismiss() }
            rooms(player).frame(maxWidth: .infinity)
            button("Power", "power") { store.togglePower(player) }
            .disabled(store.status != .live)
        }
    }

    /// What is on and where, which is also the way to the remote of another room.
    @ViewBuilder
    private func rooms(_ player: MediaPlayer) -> some View {
        let screens = store.house?.remoteScreens(besides: player) ?? []
        if screens.count > 1 {
            Menu {
                Picker("Room", selection: $id) {
                    ForEach(screens) { Text(room($0)).tag($0.id) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                heading(player, leadsElsewhere: true).frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            heading(player, leadsElsewhere: false)
        }
    }

    private func heading(_ player: MediaPlayer, leadsElsewhere: Bool) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 5) {
                Text(title(player)).font(.headline)
                if leadsElsewhere { Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true) }
            }
            if let detail = detail(player) { Text(detail).font(.footnote).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
    }

    private func title(_ player: MediaPlayer) -> String { player.title ?? store.app(on: player)?.name ?? room(player) }

    private func detail(_ player: MediaPlayer) -> String? {
        if store.isStarting(player) { return "Starting…" }
        return title(player) == room(player) ? nil : room(player)
    }

    private func room(_ player: MediaPlayer) -> String { store.house?.groupName(of: player) ?? player.name }

    private func button(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .frame(width: 46, height: 46)
                .background(.card, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    Color.backdrop
        .sheet(isPresented: .constant(true)) { RemoteSheet(id: "theatre.streamer") }
        .modifier(DemoPreview())
}
