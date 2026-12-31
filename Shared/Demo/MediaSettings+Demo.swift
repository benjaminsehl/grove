import Foundation

extension MediaSettings {
    /// Made-up playlists that show the page. Spotify doesn't have them.
    static let demo = MediaSettings(favorites: [
        Favorite(
            name: "Dinner", music: Music(uri: "spotify:playlist:demo1", title: "Slow Evenings", artwork: cover),
            volumes: ["kitchen.speaker": 0.3, "living.speaker": 0.2]
        ),
        Favorite(
            name: "Workout", music: Music(uri: "spotify:playlist:demo2", title: "Heavy Days"),
            volumes: ["gym.speaker": 0.6]
        ),
    ])

    private static let cover = Bundle.main.url(forResource: "demo-album", withExtension: "png")
}
