import SwiftUI

/// The floor from above. Each room lights up as its photos are taken, and opens when tapped.
struct FloorMapView: View {
    let map: FloorMap
    let rooms: [RoomSummary]
    let open: (RoomSummary) -> Void
    @State private var pictures: [String: UIImage] = [:]

    var body: some View {
        let house = map.house
        GeometryReader { proxy in
            let size = CGSize(width: proxy.size.width / house.width, height: proxy.size.height / house.height)
            ZStack {
                picture(size)
                ForEach(map.spaces) { space in
                    if let room = room(in: space) { button(room, space, size) }
                }
            }
            .frame(width: size.width, height: size.height)
            .offset(x: -house.minX * size.width, y: -house.minY * size.height)
        }
        .aspectRatio(map.size.width * house.width / (map.size.height * house.height), contentMode: .fit)
        .clipShape(.rect(cornerRadius: 12))
        .task(id: map.folder) { await load() }
    }

    private func room(in space: FloorMap.Space) -> RoomSummary? {
        space.room(in: rooms.map(\.place.room)).flatMap { name in rooms.first { $0.place.room == name } }
    }

    private func picture(_ size: CGSize) -> some View {
        ZStack {
            if let base = pictures["base.webp"] { Image(uiImage: base).resizable() }
            ForEach(map.spaces) { space in
                ForEach(space.glows ?? [], id: \.file) { light($0, of: space, size) }
            }
        }
        .compositingGroup()
        // It reaches past the map's edges, over what is around it.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func light(_ glow: FloorMap.Space.Glow, of space: FloorMap.Space, _ size: CGSize) -> some View {
        if let picture = pictures[glow.file], let room = room(in: space) {
            let frame = glow.frame.applying(CGAffineTransform(scaleX: size.width, y: size.height))
            Image(uiImage: picture).resizable()
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .opacity(room.progress.squareRoot())
                .blendMode(.plusLighter)
        }
    }

    private func button(_ room: RoomSummary, _ space: FloorMap.Space, _ size: CGSize) -> some View {
        let frame = space.frame.applying(CGAffineTransform(scaleX: size.width, y: size.height))
        return Button { open(room) } label: {
            Text(room.place.room)
                .font(.caption2.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(room.missingShots == 0 ? .glow : .white)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(.black.opacity(0.5), in: .capsule)
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: frame.width, height: frame.height)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(room.status)
        .position(x: frame.midX, y: frame.midY)
    }

    private func load() async {
        for file in ["base.webp"] + map.spaces.flatMap({ $0.glows ?? [] }).map(\.file) where !Task.isCancelled {
            let picture = UIImage(contentsOfFile: map.folder.appending(path: file).path)
            pictures[file] = await picture?.byPreparingForDisplay()
        }
    }
}
