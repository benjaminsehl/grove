import SwiftUI

/// Every camera at once, in a list or on the house. Once there are recordings, they all go through the day together.
struct CamerasView: View {
    @Environment(HouseStore.self) private var store
    @Environment(\.horizontalSizeClass) private var width
    @AppStorage("camerasOnHouse") private var isOnHouse = false
    @AppStorage(EventFilter.key) private var filter = EventFilter()
    /// The large one.
    @State private var chosen: Camera.ID?
    @State private var opened: HomePage?
    /// An iPad on its side, or a wide part of its screen.
    @State private var isWide = false
    private let past = PastVideo.shared

    var body: some View {
        let cameras = store.house?.cameras ?? [], recorded = store.history.recordings.start
        TabStack {
            page(of: cameras, recorded: recorded)
            .navigationTitle("Cameras")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItemGroup(placement: .topBarTrailing) { buttons(recorded: recorded) } }
            .navigationDestination(for: HomePage.self) { $0.screen }
            .navigationDestination(item: $opened) { $0.screen }
            .task { await store.history.follow() }
        }
        .onAppear { past.isInTab = true }
        .onDisappear {
            past.isInTab = false
            past.show(nil)
        }
        .onChange(of: event) { _, event in
            if let event { chosen = event.camera }
        }
    }

    private func page(of cameras: [Camera], recorded: Date?) -> some View {
        VStack(spacing: 12) {
            if isOnHouse, canShowHouse {
                CameraHouse(cameras: cameras, busy: event?.camera) { opened = .camera($0) } giveUp: { isOnHouse = false }
            } else if recorded != nil, let large = cameras.first(where: { $0.id == chosen }) ?? cameras.first {
                together(cameras, large: large)
            } else {
                list(of: cameras)
            }
            if let recorded { CameraTimeline(start: recorded) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isWide = $0 }
        .background(.backdrop)
        .overlay {
            if cameras.isEmpty { ContentUnavailableView("No cameras", systemImage: "video.fill") }
        }
    }

    @ViewBuilder
    private func buttons(recorded: Date?) -> some View {
        if let recorded { DayPicker(start: recorded) }
        if canShowHouse {
            Button(isOnHouse ? "Show as a list" : "Show on the house", systemImage: isOnHouse ? "square.grid.2x2" : "cube") {
                isOnHouse.toggle()
            }
        }
    }

    private var canShowHouse: Bool { store.house?.cameras.contains { CameraSpot.spot(of: $0) != nil } ?? false }

    /// What some camera saw at the chosen moment.
    private var event: CameraEvent? {
        past.position.flatMap { position in store.history.recordings.events.filter { filter.shows($0.kind) }.event(at: position) }
    }

    /// Before there are recordings: one below the other on an iPhone, two side by side on most iPads.
    private func list(of cameras: [Camera]) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: width == .regular ? 390 : 320), spacing: 12)], spacing: 12) {
                // Many videos at once would be too much for the Wi-Fi.
                ForEach(cameras) { CameraTile(camera: $0, startsVideo: cameras.count <= 3) }
            }
            .padding()
        }
    }

    private var isBeside: Bool { width == .regular && isWide }

    /// One large, the others beside or below it.
    @ViewBuilder
    private func together(_ cameras: [Camera], large: Camera) -> some View {
        if isBeside {
            HStack(alignment: .top, spacing: 20) {
                stage(large)
                ScrollView { others(cameras, large: large) }
                    .scrollIndicators(.hidden)
                    .frame(width: 260)
            }
            .padding([.horizontal, .top])
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            ScrollView {
                VStack(spacing: 12) {
                    stage(large)
                    others(cameras, large: large)
                }
                .padding([.horizontal, .top])
            }
        }
    }

    private func stage(_ camera: Camera) -> some View {
        Button { opened = .camera(camera.id) } label: { CameraStage(camera: camera) }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the camera")
    }

    private func others(_ cameras: [Camera], large: Camera) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 12), count: isBeside ? 1 : 2), spacing: 12) {
            ForEach(cameras.filter { $0.id != large.id }) { camera in
                Button { chosen = camera.id } label: { CameraThumbnail(camera: camera, isSmall: true) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Makes it larger")
            }
        }
    }
}

#Preview {
    CamerasView()
        .modifier(DemoPreview())
}
