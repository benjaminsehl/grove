import Foundation

extension SpotifyLibrary {
    /// Made-up music that shows the page. Spotify doesn't have it.
    static let demo = SpotifyLibrary(
        recent: [music("playlist:demo1", "Slow Evenings", "84 songs"), music("album:demo5", "Harbor Light", "Made-up Band")],
        playlists: [
            music("playlist:demo1", "Slow Evenings", "84 songs"), music("playlist:demo2", "Heavy Days", "61 songs"),
            music("playlist:demo3", "Sunday Jazz", "126 songs"), music("playlist:demo4", "Car Songs", "40 songs"),
        ],
        albums: [music("album:demo5", "Harbor Light", "Made-up Band"), music("album:demo6", "First Snow", "Another Made-up Band")]
    )

    private static func music(_ name: String, _ title: String, _ detail: String) -> Music {
        let cover = Bundle.main.url(forResource: "demo-album", withExtension: "png")
        return Music(uri: "spotify:\(name)", title: title, detail: detail, artwork: cover)
    }
}
