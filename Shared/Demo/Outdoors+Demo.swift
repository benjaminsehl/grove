#if DEBUG
extension Outdoors {
    /// Weather by a word: cloudy, fog, rain, storm, snow, or white for sun on snow.
    init(demo word: String?) {
        self.init()
        switch word {
        case "cloudy": clouds = 1
        case "fog": (clouds, isFoggy) = (1, true)
        case "rain": (clouds, falling) = (1, .rain)
        case "storm": (clouds, falling) = (1, .heavyRain)
        case "snow": (clouds, falling, isWhite) = (1, .snow, true)
        case "white": isWhite = true
        default: break
        }
    }
}
#endif
