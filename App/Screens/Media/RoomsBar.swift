import SwiftUI

/// Where the music plays and how loud. A tap on the rooms opens every speaker, and the slider moves the group together.
/// The theatre plays on its own, so there it only has the slider.
struct RoomsBar: View {
    let leader: MediaPlayer
    /// A speaker in the group on show. It changes when that speaker leaves the group.
    @Binding var member: MediaPlayer.ID?
    @Environment(HouseStore.self) private var store
    @State private var isChoosingRooms = false

    var body: some View {
        HStack(spacing: 14) {
            Button { isChoosingRooms = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "hifispeaker.fill")
                    Text(rooms).lineLimit(1)
                    if canChooseRooms {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 56)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(canChooseRooms)
            .accessibilityHint(canChooseRooms ? "Chooses where it plays, and how loud each room is" : "")
            if let volume = leader.volume, leader.state != .unreachable {
                LevelSlider(name: "\(rooms) volume", level: volume) { store.setVolume(ofGroup: leader, to: $0) }
                    .tint(.primary)
                    .frame(minWidth: 120)
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 18)
        .background(.button, in: .capsule)
        .frame(maxWidth: 440)
        .sheet(isPresented: $isChoosingRooms) { RoomsSheet(member: $member) }
    }

    private var canChooseRooms: Bool { leader.kind == .speaker }

    private var rooms: String {
        let group = store.house?.group(of: leader) ?? []
        return group.count > 1 ? "\(group.count) rooms" : leader.name
    }
}

#Preview {
    RoomsBar(leader: House.demo.speakers[0], member: .constant(nil))
        .padding()
        .modifier(DemoPreview())
}
