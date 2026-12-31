import MetalKit
import SwiftUI

/// A room you can look around in, lit by the lamps that are on in the real one. Touching a lamp controls it, and
/// touching a doorway goes through it. It fills the screen, behind the bars.
struct LiveRoom: View {
    let folder: URL
    let name: String
    /// Which way someone came in, measured from the back of the house. The view turns from there to the main part of the room.
    var heading: Float?
    var hasControlsBelow = false
    let onLeave: (Passage) -> Void
    @Environment(HouseStore.self) private var store
    @Environment(HouseZoom.self) private var zoom: HouseZoom?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.houseLight) private var light
    @State private var shown: Shown?
    @State private var happening: Happening?
    @State private var failed = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// A room that has loaded. It stays while the next one loads.
    private struct Shown {
        let name: String
        let picture: RoomPicture
        let lamps: LampTouches
        let yaw: Float
    }

    var body: some View {
        ZStack {
            if failed {
                still
            } else if let shown, let house = store.house {
                canvas(shown, in: house)
                    .id(ObjectIdentifier(shown.picture))
                    .transition(.opacity)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backdrop)
        .overlay(alignment: .top) { shade(from: .top) }
        .overlay(alignment: .bottom) { shade(from: .bottom) }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if failed {
                Text("You can’t look around right now").font(.footnote).foregroundStyle(.secondary)
            } else {
                LampLabel(lamp: shown?.lamps.lamp)
            }
        }
        .sensoryFeedback(.selection, trigger: shown?.lamps.taps ?? 0)
        .sensoryFeedback(trigger: shown?.lamps.isAtEnd ?? false) { _, isAtEnd in isAtEnd ? .impact(weight: .light) : nil }
        .accessibilityElement()
        .accessibilityLabel("3D picture of the \(name)")
        .accessibilityActions { actions }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .task(id: folder) { await load() }
        .task(id: occasion) { await follow() }
    }

    /// What is going on in the room now, and what its screen should show.
    private var occasion: Occasion? {
        guard let shown, let house = store.house, let moments = shown.picture.scene.moments,
              let room = house.rooms.first(where: { $0.name.fileName == shown.name.fileName }), let moment = house.moment(in: room, of: moments)
        else { return nil }
        let player = house.player(for: moment.name, in: room)
        // Without a title, a TV's picture is only the logo of an app.
        return Occasion(
            room: shown.name, moment: moment.name, isPlaying: player != nil && player?.state != .paused && !reducesMotion,
            poster: moment.name == .show && player?.title == nil ? nil : player?.artwork
        )
    }

    private func canvas(_ shown: Shown, in house: House) -> some View {
        let scene = shown.picture.scene
        return RoomPictureCanvas(
            picture: shown.picture,
            levels: .init(scene, of: shown.name, in: house, light: light),
            weather: RoomWeather(light, isMoving: !reducesMotion),
            happening: happening?.occasion.room == shown.name ? happening : nil,
            lamps: shown.lamps, yaw: shown.yaw, isInView: zoom?.renderer == nil, hasControlsBelow: hasControlsBelow
        ) {
            onLeave(Passage(room: $0.to, heading: scene.heading(through: $0)))
        } onLeave: {
            dismiss()
        }
    }

    /// What someone sees when the room can't be drawn: one finished view of it, with the same controls below.
    @ViewBuilder
    private var still: some View {
        if let picture = UIImage(contentsOfFile: folder.appending(path: RoomPicture.still).path) {
            Color.clear.overlay { Image(uiImage: picture).resizable().scaledToFill() }.clipped()
        } else {
            ContentUnavailableView("This room couldn’t be shown", systemImage: "cube.transparent")
        }
    }

    /// The lamps and doorways for VoiceOver, which can't point at them.
    @ViewBuilder
    private var actions: some View {
        if let scene = shown?.picture.scene, let house = store.house {
            ForEach(scene.lamps(in: house)) { lamp in
                Button("Turn \(lamp.isLit ? "off" : "on") \(lamp.name)") { store.toggle(lamp) }
            }
            ForEach(scene.ways, id: \.to) { door in
                Button("Go to \(door.to)") { onLeave(Passage(room: door.to, heading: scene.heading(through: door))) }
            }
        }
    }

    /// Keeps the room's name and the tabs readable over a white ceiling or floor.
    private func shade(from edge: UnitPoint) -> some View {
        LinearGradient(colors: [.backdrop.opacity(0.7), .backdrop.opacity(0.55), .clear], startPoint: edge, endPoint: edge == .top ? .bottom : .top)
            .frame(height: 170)
            .allowsHitTesting(false)
    }

    private func follow() async {
        guard let occasion, let shown, let moment = shown.picture.scene.moments?.first(where: { $0.name == occasion.moment })
        else { return happening = nil }
        if happening?.occasion.room != occasion.room || happening?.occasion.moment != occasion.moment { happening = nil }
        let picture: RoomMomentPicture, film: FilmScreen?
        if let happening {
            (picture, film) = (happening.picture, happening.film)
        } else {
            guard let loaded = try? await shown.picture.picture(of: moment), !Task.isCancelled else { return }
            picture = loaded
            film = moment.screen == nil ? nil : shown.picture.layers.first.flatMap { FilmScreen(device: $0.brightness.device) }
        }
        if let film, !(await film.show(still(on: moment.screen, or: occasion.poster))) { film.play(occasion.isPlaying) }
        guard !Task.isCancelled else { return }
        happening = Happening(occasion: occasion, picture: picture, film: film)
    }

    /// The picture that a screen always shows, or else the poster of what is on.
    private func still(on screen: RoomMoment.Screen?, or poster: URL?) async -> Data? {
        if let file = screen?.picture { return try? Data(contentsOf: folder.appending(path: file)) }
        guard let poster else { return nil }
        return try? await store.artwork(at: poster)
    }

    private func load() async {
        guard let device = MTLCreateSystemDefaultDevice() else { return failed = true }
        failed = false
        do {
            let walked = ContinuousClock.now + .seconds(shown == nil ? 0 : 0.35)
            let picture = if let ready = try await zoom?.picture(in: folder) { ready } else {
                try await RoomPicture(folder: folder, device: device)
            }
            guard await RoomPictureRenderer.prepare() else { throw RoomPicture.LoadError.unreadable }
            // Leaves time for the steps to the doorway.
            try await Task.sleep(until: walked)
            let next = Shown(
                name: name, picture: picture, lamps: LampTouches(scene: picture.scene, store: store),
                yaw: picture.scene.arrival(heading: reducesMotion ? nil : heading)
            )
            withAnimation(.easeInOut(duration: 0.35)) { shown = next }
            zoom?.arrive()
        } catch {
            failed = !Task.isCancelled
        }
    }
}
