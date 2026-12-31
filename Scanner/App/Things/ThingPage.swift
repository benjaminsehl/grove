import SwiftUI

/// One thing in a room: the photos it needs, its sizes, and where it came from.
struct ThingPage: View {
    @Bindable var room: RoomFile
    let id: Thing.ID

    @State private var shot: ShotChoice?
    @State private var walk: Place?
    @State private var isRemoving = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let index = room.details.things.firstIndex(where: { $0.id == id }) {
            content(room.details.things[index], $room.details.things[index])
        }
    }

    private func content(_ thing: Thing, _ binding: Binding<Thing>) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heading(thing)
                shots(thing)
                if thing.kind.suitsWalkAround, LiDAR.isAvailable { walkAround(thing) }
                sizes(binding)
                about(binding)
                Button("Remove \(thing.name)", role: .destructive) { isRemoving = true }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding()
            .frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .pageGlow(.glow.opacity(thing.missing.isEmpty ? 1 : 0.4))
        .navigationTitle(thing.name)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $shot) { DetailCameraView(room: room, thingID: id, shot: $0.shot) }
        .fullScreenCover(item: $walk) { place in
            SurfaceScanView(place: place, library: room.library) { count in
                room.change(id) { $0.walkAroundPhotos += count }
            }
        }
        .confirmationDialog("Remove \(thing.name)?", isPresented: $isRemoving) {
            Button("Remove", role: .destructive) {
                dismiss()
                room.details.remove(thing)
            }
        } message: {
            Text("It leaves the list. Its photos stay in the room’s folder.")
        }
    }

    private func heading(_ thing: Thing) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(thing.name).font(.largeTitle.weight(.semibold))
            Text(thing.status).font(.body.weight(.medium)).foregroundStyle(thing.missing.isEmpty ? .ember : .secondary)
            if let tip = thing.tip { Text(tip).font(.subheadline).foregroundStyle(.secondary) }
        }
    }

    private func shots(_ thing: Thing) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 16) {
                ForEach(thing.wanted + [.extra], id: \.name) { item in
                    ShotTile(room: room, thing: thing, shot: item) { shot = ShotChoice(shot: item) }
                }
            }
            Text("Tap to take a photo. Hold for photos you already have.").font(.footnote).foregroundStyle(.secondary)
            if !thing.skipped.isEmpty {
                Button("Ask for the skipped photos again") { room.change(id) { $0.skipped = [] } }
                    .font(.footnote.weight(.semibold)).tint(.ember)
            }
        }
    }

    private func walkAround(_ thing: Thing) -> some View {
        Button { walk = room.place.around(thing) } label: {
            ActionRow(
                title: "Walk around it", symbol: "figure.walk.motion",
                detail: thing.walkAroundPhotos > 0
                    ? "\(thing.walkAroundPhotos) photos from all around" : "Takes photos by itself as you circle it, for a 3D model"
            )
        }
        .buttonStyle(.plain)
    }

    private func sizes(_ thing: Binding<Thing>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Size").font(.headline)
            LengthRow(name: "Width", length: thing.width)
            LengthRow(name: "Depth", length: thing.depth)
            LengthRow(name: "Height", length: thing.height)
        }
        .padding(16)
        .cardBackground()
    }

    private func about(_ thing: Binding<Thing>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About it").font(.headline)
            TextField("Name", text: thing.name)
            Divider()
            TextField("Product link or maker", text: thing.product)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Divider()
            TextField("Notes, such as colour or material", text: thing.note, axis: .vertical).lineLimit(2...8)
        }
        .padding(16)
        .cardBackground()
    }
}

extension Thing {
    /// What is still missing, in a few words.
    var status: String {
        let names = missing.map { $0.name.lowercased() }
        guard !names.isEmpty else { return "All its photos are taken" }
        return "To take: " + names.prefix(2).joined(separator: ", ") + (names.count > 2 ? " and \(names.count - 2) more" : "")
    }
}

extension Place {
    /// The place for a walk around one thing in this room.
    func around(_ thing: Thing) -> Place {
        Place(building: building, floor: floor, room: room, thing: thing.folder)
    }
}
