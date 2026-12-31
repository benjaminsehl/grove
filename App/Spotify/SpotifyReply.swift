import Foundation

/// What Spotify's Web API answers, with only the parts the app shows.
/// https://developer.spotify.com/documentation/web-api
enum SpotifyReply {
    struct Page<Item: Decodable>: Decodable {
        /// Spotify leaves gaps for things it can't show.
        let items: [Item?]
        let next: URL?
    }

    struct Image: Decodable {
        let url: URL
    }

    struct Artist: Decodable {
        let name: String
    }

    struct Playlist: Decodable {
        struct Count: Decodable {
            let total: Int
        }

        struct Owner: Decodable {
            let display_name: String?
        }

        let name: String
        let uri: String
        let images: [Image]?
        let owner: Owner?
        /// How many songs it has. Only the person's own playlists say so.
        let items: Count?

        var music: Music {
            let songs = items.map { $0.total == 1 ? "1 song" : "\($0.total) songs" }
            return Music(uri: uri, title: name, detail: songs ?? owner?.display_name, artwork: images?.first?.url)
        }
    }

    struct Album: Decodable {
        let name: String
        let uri: String
        let images: [Image]?
        let artists: [Artist]

        var music: Music { Music(uri: uri, title: name, detail: artists.names, artwork: images?.first?.url) }
    }

    struct Track: Decodable {
        let name: String
        let uri: String
        let album: Album?
        let artists: [Artist]

        var music: Music { Music(uri: uri, title: name, detail: artists.names, artwork: album?.images?.first?.url) }
    }

    struct SavedAlbum: Decodable {
        let album: Album
    }

    /// Where a song was played from.
    struct Context: Decodable {
        let uri: String
    }

    struct Played: Decodable {
        let track: Track
        let context: Context?
    }

    struct Playing: Decodable {
        struct Item: Decodable {
            let name: String
        }

        let item: Item?
        let context: Context?
    }

    /// What Spotify can play on right now.
    struct Devices: Decodable {
        struct Device: Decodable {
            let id: String?
            let name: String
            let type: String
            let is_restricted: Bool
        }

        let devices: [Device]

        /// The one with the receiver's name, or else the only one that Spotify calls a receiver.
        func receiver(named name: String) -> String? {
            let open = devices.filter { !$0.is_restricted && $0.id != nil }
            if let match = open.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) { return match.id }
            let receivers = open.filter { $0.type.lowercased() == "avr" }
            return receivers.count == 1 ? receivers[0].id : nil
        }
    }

    struct Search: Decodable {
        let playlists: Page<Playlist>?
        let albums: Page<Album>?
        let tracks: Page<Track>?

        var results: SpotifyResults {
            SpotifyResults(
                playlists: playlists?.items.compactMap { $0?.music } ?? [],
                albums: albums?.items.compactMap { $0?.music } ?? [],
                songs: tracks?.items.compactMap { $0?.music } ?? []
            )
        }
    }
}

private extension [SpotifyReply.Artist] {
    var names: String { map(\.name).joined(separator: ", ") }
}
