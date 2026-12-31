import SwiftUI

/// A floor of the house from above, lit where it's captured, and its rooms as a list.
struct HouseScanView: View {
    let library: ScanLibrary

    @AppStorage("scanBuilding") private var buildingName = Building.home.name
    @AppStorage("scanFloor") private var floorName = "Main floor"
    @State private var path: NavigationPath
    @State private var rooms: [RoomSummary] = []
    @State private var isAdding = false
    @State private var newRoom = ""
    @Environment(\.dismiss) private var dismiss

    /// Opens at one room when there is one, with the house behind it.
    init(library: ScanLibrary, room: ScanRoom?) {
        self.library = library
        _path = State(initialValue: NavigationPath(room.map { [$0.place] } ?? []))
    }

    private var building: Building { Building.all.first { $0.name == buildingName } ?? .home }
    private var floor: Building.Floor { building.areas.first { $0.name == floorName } ?? building.areas[0] }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView { content }
            .pageGlow(.glow.opacity(0.3 + 0.7 * progress))
            .navigationDestination(for: Place.self) { RoomPage(place: $0, library: library) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark", action: dismiss.callAsFunction) }
                ToolbarItem { buildings }
            }
            .onAppear(perform: refresh)
            .onChange(of: buildingName) { refresh() }
            .onChange(of: floorName) { refresh() }
            .alert("Another room", isPresented: $isAdding) { nameNewRoom }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            heading
            floors
            if let map = FloorMap.showing(floor.name, of: building.name) {
                FloorMapView(map: map, rooms: rooms) { path.append($0.place) }
            }
            ForEach(rooms) { room in
                NavigationLink(value: room.place) { RoomRow(room: room) }.buttonStyle(.plain)
            }
            Button("Another room", systemImage: "plus") { isAdding = true }
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding()
        .frame(maxWidth: 760).frame(maxWidth: .infinity)
    }

    private var progress: Double {
        rooms.isEmpty ? 0 : rooms.reduce(0) { $0 + $1.progress } / Double(rooms.count)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(progress, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 80, weight: .semibold))
                .tracking(-3)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("\(floor.name) captured").font(.body.weight(.medium))
            Text("\(rooms.count { $0.missingShots == 0 }) of \(rooms.count) rooms have every photo")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var floors: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(building.areas) { area in
                    Button(area.name) { floorName = area.name }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .foregroundStyle(area == floor ? .black : .primary)
                        .background(area == floor ? .glow : .card, in: .capsule)
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(area == floor ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var buildings: some View {
        Menu(building.name, systemImage: "house") {
            Picker("Building", selection: $buildingName) {
                ForEach(Building.all) { Text($0.name).tag($0.name) }
            }
        }
    }

    @ViewBuilder private var nameNewRoom: some View {
        TextField("Name", text: $newRoom)
        Button("Cancel", role: .cancel) { newRoom = "" }
        Button("Add") {
            let name = newRoom.trimmingCharacters(in: .whitespaces)
            newRoom = ""
            if !name.isEmpty { path.append(Place(building: building.name, floor: floor.name, room: name)) }
        }
    }

    /// Reads the rooms on the plans, then any the person added.
    private func refresh() {
        let scans = library.scans()
        let anyRoom = Place(building: building.name, floor: floor.name, room: "")
        let added = library.rooms(on: anyRoom).filter { !floor.rooms.contains($0) }
        rooms = (floor.rooms + added).map {
            RoomSummary(Place(building: building.name, floor: floor.name, room: $0), library: library, scans: scans)
        }
    }
}
