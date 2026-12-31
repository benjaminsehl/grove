import SwiftUI

/// One camera at a time. The Crown goes to the next one.
struct CamerasPage: View {
    @Environment(HouseStore.self) private var store
    @State private var shown: Camera.ID?

    var body: some View {
        let cameras = store.house?.cameras ?? []
        TabView(selection: $shown) {
            ForEach(cameras) { camera in
                CameraPage(camera: camera, isShown: camera.id == (shown ?? cameras.first?.id)).tag(Optional(camera.id))
            }
        }
        .tabViewStyle(.verticalPage)
    }
}

/// What a camera sees, with a new picture about every two seconds. A tap makes it fill the screen, to look from side to side.
private struct CameraPage: View {
    let camera: Camera
    let isShown: Bool
    @Environment(HouseStore.self) private var store
    @State private var isFilled = false

    var body: some View {
        let picture = store.cameras.latest[camera.id]
        ZStack {
            if isFilled { wide(picture) } else { whole(picture) }
        }
        .contentShape(.rect)
        .onTapGesture { withAnimation(.smooth) { isFilled.toggle() } }
        .accessibilityLabel(camera.name)
        .modifier(FollowCamera(camera: camera, interval: .seconds(2), isNeeded: isShown))
    }

    @ViewBuilder
    private func buttons(_ picture: CameraPicture?) -> some View {
        label(picture).frame(maxWidth: .infinity, alignment: .leading)
        if let room = camera.room.flatMap({ store.house?.room($0) }), !room.reachableLights.isEmpty {
            CornerButton(name: "\(room.name) lights", symbol: "lightbulb.fill", isOn: room.isLit) { store.toggle(room) }
        }
    }

    private func whole(_ picture: CameraPicture?) -> some View {
        CameraStill(picture: picture)
            .aspectRatio(16 / 9, contentMode: .fit)
            .ignoresSafeArea(edges: .horizontal)
            .corners { buttons(picture) }
    }

    /// As high as the screen, and wider.
    private func wide(_ picture: CameraPicture?) -> some View {
        GeometryReader { proxy in
            ScrollView(.horizontal) {
                CameraStill(picture: picture).frame(width: proxy.size.height * 16 / 9, height: proxy.size.height)
            }
            .defaultScrollAnchor(.center)
            .scrollIndicators(.hidden)
        }
        .ignoresSafeArea()
    }

    /// The camera's name, and how old its picture is when that is worth knowing.
    private func label(_ picture: CameraPicture?) -> some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(camera.name).font(.footnote.weight(.semibold))
                if let status = camera.status(of: picture, at: context.date) {
                    Text(status).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }
}

#Preview {
    NavigationStack { CamerasPage() }.modifier(DemoPreview())
}
