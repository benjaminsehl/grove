import SwiftUI

/// The first screen: the house as an open dollhouse, with a drawer of controls for the part in view.
struct HomeView: View {
    @Environment(HouseStore.self) private var store
    @Environment(FloorChoice.self) private var choice
    @Environment(\.houseLight) private var light
    @AppStorage("houseAngle") private var angle = HouseAngle.dollhouse
    @Environment(\.tabReturns) private var returns
    @State private var path = NavigationPath()
    @State private var zoom = HouseZoom()
    @State private var screen = CGRect.zero
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    /// The room tapped last on this floor. Its controls take the place of the house's.
    @State private var chosenRoom: Room.ID?
    @State private var isShowingConnection = false
    /// How tall what the closed drawer shows is.
    @State private var drawerHeight = DrawerSize.scene

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let house = store.house {
                    content(house)
                } else {
                    ContentUnavailableView("No house yet", systemImage: "house", description: Text("Check the connection to Home Assistant."))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { HouseSky(light: light) }
            .navigationTitle("Grove")
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: Room.ID.self) { RoomView(id: $0).clearOfTabBar() }
            .navigationDestination(for: HomePage.self) { $0.screen }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { isShowingConnection = true }
                        .tint(.secondary)
                }
                // Quiet, without the usual glass around it, because the house is what matters here.
                .sharedBackgroundVisibility(.hidden)
            }
            .clearOfTabBar()
        }
        .onChange(of: returns) {
            path = NavigationPath()
            chosenRoom = nil
        }
        .onChange(of: choice.floor) { chosenRoom = nil }
        .environment(zoom)
        .task { await zoom.prepare() }
        .overlay {
            ZStack {
                Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { screen = $0 }
                if let renderer = zoom.renderer { HouseZoomView(renderer: renderer).transition(.opacity) }
            }
            .ignoresSafeArea()
            .allowsHitTesting(zoom.renderer != nil)
            .accessibilityHidden(true)
        }
        .sheet(isPresented: $isShowingConnection) { SettingsView() }
    }

    /// On a wide screen the controls sit beside the house. Otherwise the house fills the screen, wider than a phone, and
    /// the controls are in a drawer over it.
    private func content(_ house: House) -> some View {
        GeometryReader { proxy in
            let floors = house.picturedFloors
            let floor = house.picturedFloor(choice.floor)
            let hiddenRooms = house.hiddenRooms(from: angle)
            let room = ((floor.map { house.rooms(on: $0) } ?? []) + hiddenRooms).first { $0.id == chosenRoom }
            if proxy.size.width > proxy.size.height {
                HStack(alignment: .top, spacing: 24) {
                    picture(house, floors, floor, isBesidePanel: true)
                        // Not in the panel, where a scene would come in its place.
                        .overlay(alignment: .topTrailing) {
                            if let room { CloseRoom(name: room.name) { chosenRoom = nil } }
                        }
                    sidePanel(house, room, hiddenRooms).frame(width: min(380, proxy.size.width * 0.4))
                }
                .padding()
            } else {
                ZStack(alignment: .bottom) {
                    picture(
                        house, floors, floor, spread: proxy.size.width < 600 ? 1.6 : 1,
                        markerLift: max(0, drawerHeight - DrawerSize.scene)
                    )
                        .padding(.bottom, DrawerSize.closed)
                    HomeDrawer(
                        house: house, room: room, hiddenRooms: hiddenRooms, space: proxy.size.height, firstHeight: $drawerHeight
                    ) { chosenRoom = $0 }
                }
            }
        }
    }

    private var sky: Color { light.sky.topColor }

    /// - Parameter markerLift: how far the names of the floors move up, for a drawer that got taller.
    private func picture(
        _ house: House, _ floors: [Floor], _ floor: Floor?, spread: CGFloat = 1, markerLift: CGFloat = 0, isBesidePanel: Bool = false
    ) -> some View {
        ZStack(alignment: .topLeading) {
            if let floor {
                let shown = Binding { floor.id } set: { choice.floor = $0 }
                FloorPager(
                    house: house, floors: floors, floor: shown, angle: angle, spread: spread, markerLift: markerLift, chosenRoom: chosenRoom
                ) { room in
                    chosenRoom = room.id
                } onHold: { room in
                    // Also shows how bright it got, and the way back if it was the wrong room.
                    chosenRoom = room.id
                    store.toggle(room)
                } onOpen: { open($0) } onOpenCar: { path.append(HomePage.car) }
                // On a phone the garage would reach up behind the words.
                .padding(.top, spread > 1 ? 24 : 0)
            }
            VStack(alignment: .leading, spacing: 4) {
                StatusLine(house: house, showsHouse: true)
                HouseNews(house: house)
            }
            // Beside the panel, the page already has this margin.
            .padding(.horizontal, isBesidePanel ? 0 : 16)
            .padding(.bottom, 60)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Keeps the words readable where the garden reaches up behind them.
            .background {
                LinearGradient(colors: [sky, sky.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func open(_ entrance: RoomEntrance) {
        guard !reducesMotion else { return path.append(entrance.page) }
        Task { await zoom.enter(entrance, in: screen, light: light) { path.append(entrance.page) } }
    }

    private func sidePanel(_ house: House, _ room: Room?, _ hiddenRooms: [Room]) -> some View {
        ScrollView {
            VStack(spacing: DrawerSize.gap) {
                if let room {
                    RoomBar(house: house, room: room)
                    RoomPanel(house: house, room: room)
                } else {
                    // A swipe across a scene must not run it. The page already takes the ones that go up or down.
                    SceneTiles(house: house)
                        .gesture(UprightDrag(isEnabled: true, takes: { abs($0.x) >= abs($0.y) }, onMove: { _ in }, onEnd: { _ in }))
                    HousePanel(controls: house.controls(for: hiddenRooms)) { chosenRoom = $0.id }
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

#Preview {
    HomeView()
        .modifier(DemoPreview())
}
