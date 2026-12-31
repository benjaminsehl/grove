import SwiftUI

/// Where the music plays and how loud, over the page it belongs to.
struct RoomsSheet: View {
    /// A speaker in the group on show. The group is found through it, because leaders change.
    @Binding var member: MediaPlayer.ID?
    @Environment(HouseStore.self) private var store
    /// As tall as what is in it, so that nothing waits unseen below the edge.
    @State private var height: CGFloat = 480

    var body: some View {
        ScrollView {
            if let leader = store.house?.leader(withMember: member) {
                SpeakerVolumes(leader: leader, member: $member)
                    .padding()
                    .padding(.top, 8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
        }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(.backdrop)
    }
}
