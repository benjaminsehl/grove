import SwiftUI

/// A room in the list, with how much of it is captured.
struct RoomRow: View {
    let room: RoomSummary

    var body: some View {
        HStack(spacing: 14) {
            ProgressRing(progress: room.progress).frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(room.place.room).font(.body.weight(.semibold))
                Text(room.status).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .padding(16)
        .cardBackground()
        .contentShape(.rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}
