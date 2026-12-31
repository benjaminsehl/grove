import SwiftUI

/// A thing in the room's list, with its newest photo and what it still needs.
struct ThingRow: View {
    let room: RoomFile
    let thing: Thing

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let photo = thing.photos.last {
                    PhotoThumbnail(file: room.url(of: photo))
                } else {
                    Image(systemName: thing.kind.symbol).font(.title3).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(.backdrop)
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(.rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(thing.name).font(.body.weight(.semibold))
                Text(thing.status).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            ProgressRing(progress: progress).frame(width: 24, height: 24)
        }
        .padding(12)
        .cardBackground()
        .contentShape(.rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    private var progress: Double {
        thing.wanted.isEmpty ? 1 : 1 - Double(thing.missing.count) / Double(thing.wanted.count)
    }
}
