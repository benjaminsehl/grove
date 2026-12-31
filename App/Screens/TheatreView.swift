import SwiftUI

/// The theatre: what is on, one button for everything, and the remote.
struct TheatreView: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        VStack(spacing: 16) {
            if let theatre = store.house?.theatre {
                header(theatre)
                if let player = store.house?.watching ?? theatre.streamer ?? theatre.console { RemoteView(player: player) }
            }
        }
        .frame(maxWidth: 480)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.backdrop)
        .navigationTitle("Theatre")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ theatre: Theatre) -> some View {
        HStack {
            Text(title(theatre)).font(.title2.weight(.semibold)).lineLimit(2)
            Spacer()
            TheatrePower(theatre: theatre)
        }
    }

    private func title(_ theatre: Theatre) -> String {
        if store.status != .live || theatre.reachableNames.isEmpty { return "Offline" }
        guard theatre.isOn else { return "Off" }
        switch theatre.projector?.change {
        case .warming: return "Warming up…"
        case .cooling: return "Cooling down…"
        case nil: return store.house?.watching?.pictureTitle ?? "On"
        }
    }
}

#Preview {
    NavigationStack { TheatreView() }
        .modifier(DemoPreview())
}
