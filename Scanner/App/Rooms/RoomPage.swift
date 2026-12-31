import SwiftUI

/// One room: photograph it, measure it, work through the things in it, and send it.
struct RoomPage: View {
    let library: ScanLibrary
    @State private var room: RoomFile
    @State private var scanner: RoomScanner
    @State private var scans: [Scan] = []
    @State private var scan: RoomScan?
    @State private var isAdding = false

    init(place: Place, library: ScanLibrary) {
        self.library = library
        _room = State(initialValue: RoomFile(place: place, library: library))
        _scanner = State(initialValue: RoomScanner(library: library))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heading
                if LiDAR.isAvailable { wholeRoom }
                things
                MeasurementsCard(measurements: $room.details.measurements)
                notes
                SendButton(package: RoomPackage(library: library, place: room.place), details: room.details, scans: scans.map(\.id))
            }
            .padding()
            .frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .pageGlow(.glow.opacity(0.3 + 0.7 * room.details.progress))
        .navigationTitle(room.place.room)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Thing.ID.self) { ThingPage(room: room, id: $0) }
        .toolbar { Button("Add something", systemImage: "plus") { isAdding = true } }
        .sheet(isPresented: $isAdding) { NewThingView(room: room) }
        .fullScreenCover(item: $scan, onDismiss: loadScans) { cover($0) }
        .onAppear(perform: loadScans)
        .alert("Something didn’t save", isPresented: hasProblem) {} message: { Text(room.problem ?? "") }
    }

    private var hasProblem: Binding<Bool> {
        Binding { room.problem != nil } set: { if !$0 { room.problem = nil } }
    }

    private var heading: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(room.place.room).font(.largeTitle.weight(.semibold))
                Text(room.details.missingShots == 0 ? "Every photo is taken" : "\(room.details.missingShots) photos to take")
                    .font(.body.weight(.medium)).foregroundStyle(.secondary)
            }
            Spacer()
            ProgressRing(progress: room.details.progress, width: 7).frame(width: 64, height: 64)
        }
    }

    private var wholeRoom: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The whole room").font(.headline).foregroundStyle(.secondary)
            Button { scan = .photos } label: {
                ActionRow(
                    title: "Photograph it all", symbol: "camera.viewfinder",
                    detail: photoCount(.photos) ?? "Takes sharp photos by itself as you move slowly", isDone: photoCount(.photos) != nil
                )
            }
            if room.place.suitsRoomPlan {
                Button { scan = .walls } label: {
                    ActionRow(
                        title: "Outline the walls", symbol: "cube.transparent",
                        detail: photoCount(.walls) ?? "Uses LiDAR. Check its sizes with a tape", isDone: photoCount(.walls) != nil
                    )
                }
            }
            if room.place.floor == Place.attic {
                Text(
                    "Turn on every light, and step only on boards or joists. Go slowly from one end to the other, then "
                        + "come back. Point at both slopes, the floor, the framing and each end wall."
                )
                .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private var things: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Things in it").font(.headline).foregroundStyle(.secondary)
            ForEach(room.details.things) { thing in
                NavigationLink(value: thing.id) { ThingRow(room: room, thing: thing) }.buttonStyle(.plain)
            }
            Button { isAdding = true } label: {
                ActionRow(title: "Add something", symbol: "plus", detail: "A lamp, a chair, a picture on the wall")
            }
            .buttonStyle(.plain)
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notes").font(.headline)
            TextField("Paint colours, or what a render should change", text: $room.details.note, axis: .vertical).lineLimit(2...8)
        }
        .padding(16)
        .cardBackground()
    }

    @ViewBuilder private func cover(_ scan: RoomScan) -> some View {
        switch scan {
        case .photos: SurfaceScanView(place: room.place, library: library)
        case .walls: RoomScanView(place: room.place, scanner: scanner)
        }
    }

    /// The newest finished scan of this sort, or nil when there is none.
    private func photoCount(_ kind: RoomScan) -> String? {
        scans.first { ($0.isSharp ?? false) == (kind == .photos) }.map { "\($0.photoCount) photos, \($0.startedAt.formatted(.relative(presentation: .named)))" }
    }

    private func loadScans() {
        scans = library.scans().filter { $0.place == room.place && $0.finishedAt != nil }
    }
}
