import SwiftUI

/// One camera, live or earlier, with the other cameras to switch to and the lights of its room to see better by.
struct CameraView: View {
    @State private var id: Camera.ID
    @Environment(HouseStore.self) private var store
    @Environment(RestTimer.self) private var restTimer: RestTimer?
    private let past = PastVideo.shared

    /// Starts on one camera.
    init(id: Camera.ID) {
        _id = State(initialValue: id)
    }

    var body: some View {
        let cameras = store.house?.cameras ?? [], recorded = store.history.recordings.starts[id]
        VStack(spacing: 16) {
            if let camera = cameras.first(where: { $0.id == id }) {
                picture(from: camera, isRecorded: recorded != nil)
                if let recorded { CameraTimeline(start: recorded, camera: camera) }
                if cameras.count > 1 { others(among: cameras) }
                if let room = camera.room.flatMap({ store.house?.room($0) }), !room.lights.isEmpty {
                    RoomLightsCard(room: room, title: "Lights").frame(maxWidth: 420).padding(.horizontal)
                }
            } else {
                ContentUnavailableView("This camera is gone", systemImage: "video.slash")
            }
        }
        .padding(.bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backdrop)
        .navigationTitle(store.house?.name(of: id) ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let recorded {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if past.position != nil, canFollow { KeepInViewButton() }
                    DayPicker(start: recorded)
                }
            }
        }
        // An iPad on the counter would otherwise cover the camera with its clock.
        .onAppear { restTimer?.hold(true) }
        .onDisappear {
            restTimer?.hold(false)
            // Opened from elsewhere, a camera is live again the next time.
            if !past.isInTab { past.show(nil) }
        }
        .task { await store.history.follow() }
    }

    /// Whether the recorder noted where people were.
    private var canFollow: Bool {
        store.history.recordings.events(on: id).contains { $0.kind == .person && !$0.path.isEmpty }
    }

    /// Each camera has a video and a zoom of its own.
    private func picture(from camera: Camera, isRecorded: Bool) -> some View {
        Group {
            if past.position == nil {
                LiveCamera(camera: camera, isTimed: isRecorded)
            } else {
                PastCamera(camera: camera)
                    .modifier(KeepInView(camera: camera.id))
                    .aspectRatio(store.cameras.latest[camera.id].size, contentMode: .fit)
                    .modifier(PinchZoom())
            }
        }
        .id(camera.id)
    }

    private func others(among cameras: [Camera]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                ForEach(cameras.filter { $0.id != id }) { camera in
                    Button { id = camera.id } label: { CameraThumbnail(camera: camera, isSmall: true) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Switches to this camera")
                }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
        .frame(height: 98)
        // In the middle when they all fit.
        .defaultScrollAnchor(.center, for: .alignment)
    }
}

#Preview {
    NavigationStack { CameraView(id: "porch.camera") }
        .modifier(DemoPreview())
}
