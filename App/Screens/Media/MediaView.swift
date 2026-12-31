import SwiftUI

/// What is on, then shelves of movies, games and music that start with one tap. With room for two columns, what is on
/// stays beside the shelves.
struct MediaView: View {
    @Environment(HouseStore.self) private var store
    /// The screen, or a speaker in the group, on show. A group is found through it, because leaders change.
    @State private var member: MediaPlayer.ID?
    @State private var remote: MediaPlayer?
    /// The group whose song shows in full: it has played since this page opened, or was tapped.
    @State private var opened: MediaPlayer.ID?
    @State private var isChoosingRooms = false
    @State private var isOpen = false
    @Environment(\.scenePhase) private var scenePhase
    /// The room that films were last picked for, or whose remote was last used.
    @AppStorage("movieScreen") private var lastScreen = ""
    @State private var isWide = false
    @State private var coverColors: [Color]?
    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        TabStack {
            scroller
                .navigationTitle("Media")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: HomePage.self) { $0.screen }
                .toolbar { remoteButton }
        }
        .background { volumeButtons }
        .onAppear { isOpen = true }
        .onDisappear { isOpen = false }
        .onChange(of: isOpen) { isOpen ? openPlaying() : (opened = nil) }
        .sheet(item: $remote) { RemoteSheet(id: $0.id) }
        .sheet(isPresented: $isChoosingRooms) { RoomsSheet(member: $member) }
        .onChange(of: playing) { openPlaying() }
        .onChange(of: scenePhase) { scenePhase == .background ? (opened = nil) : openPlaying() }
        .onChange(of: store.starting.speaker) { member = store.starting.speaker ?? member }
        // A film or game that starts takes over from a room that was chosen before.
        .onChange(of: store.house?.watching?.id) { if store.house?.watching != nil { member = nil } }
        .onChange(of: store.startingScreen?.id) { _, screen in
            guard let screen else { return }
            member = screen
            withAnimation { position.scrollTo(edge: .top) }
        }
        .task(id: shown?.artwork) { coverColors = await CoverColors.colors(of: shown?.artwork) }
        .task(id: store.status) {
            guard store.status == .live else { return }
            await store.shelf.load()
            if let console = store.house?.theatre?.console { await store.shelf.loadGames(on: console.id) }
        }
    }

    private var scroller: some View {
        ScrollView {
            page
                .frame(maxWidth: 1240)
                .frame(maxWidth: .infinity)
                .noticesColumns($isWide)
                .padding()
        }
        .scrollPosition($position)
        .background { CoverGlow(colors: coverColors) }
        .overlay {
            if store.house?.players.isEmpty ?? true {
                ContentUnavailableView("Nothing to play on", systemImage: "hifispeaker")
            }
        }
    }

    @ToolbarContentBuilder
    private var remoteButton: some ToolbarContent {
        if let screen = store.house?.remoteScreen(shown: shown?.id, last: lastScreen) {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Remote", systemImage: "av.remote.fill") { remote = screen }
            }
        }
    }

    /// The phone's buttons move the volume of what is on show. They stay with the remote while that is open, but this keeps
    /// listening, because coming and going would change how loud the phone is.
    @ViewBuilder
    private var volumeButtons: some View {
        if isOpen, scenePhase == .active, store.status == .live, let shown, shown.hasPicture || shown.state == .playing {
            VolumeButtons { if remote == nil { store.stepVolume(onShow: shown, isLouder: $0) } }.frame(width: 1, height: 1)
        }
    }

    @ViewBuilder
    private var page: some View {
        if isWide, let shown {
            HStack(alignment: .top, spacing: 28) {
                playing(shown).frame(width: 370)
                // The tiles scroll out of their shelves, but not over what is playing.
                shelves.mask { Rectangle().padding(.leading, -8).padding([.vertical, .trailing], -40) }
            }
        } else {
            VStack(alignment: .leading, spacing: 18) {
                if let shown { playing(shown) }
                shelves
            }
        }
    }

    private var shelves: some View {
        VStack(alignment: .leading, spacing: 18) {
            MoviesShelf { remote = $0 }
            GamesShelf { remote = $0 }
            // Without a song on show, this is the way to the speakers.
            FavoritesRow(leader: musicLeader, onRooms: shown == nil && musicLeader != nil ? { isChoosingRooms = true } : nil)
            SpacesSection()
            YourSpotify(leader: musicLeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func playing(_ player: MediaPlayer) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            let choices = choices(besides: player)
            if choices.count > 1 { picker(choices, shown: player) }
            if player.hasPicture {
                WatchingView(player: player) { remote = player }
            } else if player.state != .playing, opened != player.id {
                PausedSong(leader: player) { withAnimation { opened = player.id } }
            } else {
                SongView(leader: player, member: $member, showsRooms: true)
            }
        }
    }

    /// Everything that is on, to switch between when there is more than one.
    private func picker(_ choices: [MediaPlayer], shown: MediaPlayer) -> some View {
        ChoiceChips(choices: choices.map(\.id), chosen: shown.id) { member = $0 } name: { id in
            choices.first { $0.id == id }.flatMap { store.house?.groupName(of: $0) } ?? ""
        } symbol: { id in
            choices.first { $0.id == id }?.hasPicture == true ? "tv" : "music.note"
        }
    }

    /// Nil when nothing is on. A screen that was just asked for shows at once.
    private var shown: MediaPlayer? {
        if let starting = store.startingScreen, member == nil || member == starting.id { return starting }
        guard let player = store.house?.player(onShow: member) else { return nil }
        return player.hasPicture || player.hasSong ? player : nil
    }

    private var playing: MediaPlayer.ID? { shown?.state == .playing ? shown?.id : nil }

    private func openPlaying() {
        if let playing { opened = playing }
    }

    private func choices(besides player: MediaPlayer) -> [MediaPlayer] {
        let choices = store.house?.choices(besides: player) ?? []
        return choices.contains { $0.id == player.id } ? choices : [player] + choices
    }

    /// The group that new music starts with. A film has no rooms to offer.
    private var musicLeader: MediaPlayer? {
        guard let shown, !shown.hasPicture else { return store.house?.mainLeader }
        return shown
    }
}

#Preview {
    MediaView()
        .modifier(DemoPreview())
}
