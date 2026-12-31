import SwiftUI

/// Takes a link copied in Spotify. This works without signing in, and for playlists Spotify makes for people.
struct PasteLinkCard: View {
    let onMusic: (Music) -> Void
    @State private var problem: String?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Link").font(.subheadline.weight(.semibold))
                if let problem { Text(problem).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer()
            PasteButton(payloadType: String.self) { texts in
                Task { await open(texts.first ?? "") }
            }
            .labelStyle(.titleOnly)
            .buttonBorderShape(.capsule)
            .controlSize(.small)
            .tint(.wall)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .cardBackground()
    }

    private func open(_ text: String) async {
        guard let link = SpotifyLink(text) else {
            problem = "That isn’t a link to a Spotify playlist, album or song."
            return
        }
        do {
            onMusic(try await link.music())
            problem = nil
        } catch {
            problem = "Spotify doesn’t know that link."
        }
    }
}
