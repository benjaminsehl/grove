import SwiftUI

/// The house in 3D with the cameras on it, in the light of the chosen moment. A drag turns it, a pinch brings it closer, and
/// two taps put it back.
struct CameraHouse: View {
    let cameras: [Camera]
    /// The camera that sees something at the chosen moment.
    let busy: Camera.ID?
    let open: (Camera.ID) -> Void
    /// Called when this device can't show the house.
    let giveUp: () -> Void

    @Environment(HouseStore.self) private var store
    @State private var kit: HouseModelKit?
    @State private var orbit = HouseOrbit()
    @State private var dragged = CGSize.zero
    @State private var pinched = 1.0
    private let past = PastVideo.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let daylight = Daylight(at: past.position ?? context.date, sunrise: store.house?.sunrise, sunset: store.house?.sunset)
            ZStack {
                if let kit {
                    HouseModelView(kit: kit, orbit: orbit, daylight: daylight, parking: parking)
                        .transition(.opacity)
                    CameraPins(cameras: cameras, orbit: orbit, busy: busy, open: open)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(.rect)
        .gesture(turning.simultaneously(with: pinching))
        .simultaneousGesture(TapGesture(count: 2).onEnded { orbit.reset() })
        .task {
            guard kit == nil else { return }
            do {
                let kit = try await HouseModelKit()
                withAnimation { self.kit = kit }
            } catch is CancellationError {
                return
            } catch {
                giveUp()
            }
        }
        .task(id: past.choice) { await past.playPreviews() }
        .onChange(of: busy, initial: true) { _, busy in
            if let spot = cameras.first(where: { $0.id == busy }).flatMap(CameraSpot.spot) { orbit.show(spot) }
        }
    }

    /// The car, when it is at home but not in the garage. Where it was earlier isn't known.
    private var parking: HouseModelRenderer.Parking? {
        guard past.position == nil, let car = store.house?.car, car.isHome, !car.isInGarage, !car.isInUse else { return nil }
        return HouseOrbit.parking
    }

    private var turning: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { drag in
                orbit.drag(by: CGSize(width: drag.translation.width - dragged.width, height: drag.translation.height - dragged.height))
                dragged = drag.translation
            }
            .onEnded { drag in
                dragged = .zero
                orbit.release(at: UIAccessibility.isReduceMotionEnabled ? .zero : drag.velocity)
            }
    }

    private var pinching: some Gesture {
        MagnifyGesture()
            .onChanged {
                orbit.zoom(by: Float($0.magnification / pinched))
                pinched = $0.magnification
            }
            .onEnded { _ in pinched = 1 }
    }
}

/// What each camera sees, round and at its place on the house. Those on the far side are hidden.
private struct CameraPins: View {
    let cameras: [Camera]
    let orbit: HouseOrbit
    let busy: Camera.ID?
    let open: (Camera.ID) -> Void
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        GeometryReader { geometry in
            ForEach(cameras) { pin(for: $0, in: geometry.size) }
        }
    }

    @ViewBuilder
    private func pin(for camera: Camera, in view: CGSize) -> some View {
        if let spot = CameraSpot.spot(of: camera) {
            let isBusy = camera.id == busy, size = pinSize(isBusy: isBusy), shows = isBusy || orbit.sees(spot)
            CameraPin(camera: camera, isBusy: isBusy)
                .frame(width: size, height: size)
                // Not a button, so that a drag can start here and turn the house.
                .onTapGesture { open(camera.id) }
                .position(place(of: spot, size: size, in: view))
                .opacity(shows ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: shows)
                .animation(.snappy, value: isBusy)
                .allowsHitTesting(shows)
                .accessibilityHidden(!shows)
                .zIndex(isBusy ? 1 : 0)
        }
    }

    private func pinSize(isBusy: Bool) -> CGFloat {
        let size: CGFloat = width == .regular ? 62 : 50
        return isBusy ? size * 1.7 : size
    }

    /// Stays on the screen when its place on the house doesn't.
    private func place(of spot: CameraSpot, size: CGFloat, in view: CGSize) -> CGPoint {
        let point = orbit.point(of: spot.place, in: view), edge = size / 2 + 4
        return CGPoint(x: max(edge, min(view.width - edge, point.x)), y: max(edge, min(view.height - edge, point.y)))
    }
}

private struct CameraPin: View {
    let camera: Camera
    let isBusy: Bool
    @Environment(HouseStore.self) private var store
    private let past = PastVideo.shared

    var body: some View {
        Color.card
            .overlay {
                if past.position == nil { CameraStill(picture: store.cameras.latest[camera.id]).scaledToFill() } else { PastPicture(camera: camera.id) }
            }
            .clipShape(.circle)
            .padding(2.5)
            .background(isBusy ? Color.glow : .white, in: .circle)
            .shadow(color: .black.opacity(0.6), radius: 6, y: 3)
            .contentShape(.circle)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(camera.name)
            .accessibilityAddTraits(.isButton)
            .modifier(FollowCamera(camera: camera, interval: .seconds(10), isNeeded: past.position == nil))
    }
}
