import SwiftUI

/// Speakers or TVs in one card, with a line between them.
struct PlayerList<Row: View>: View {
    let players: [MediaPlayer]
    @ViewBuilder let row: (MediaPlayer) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(players) { player in
                row(player)
                if player.id != players.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }
}
