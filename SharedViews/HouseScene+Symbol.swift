extension HouseScene {
    /// Everyday scenes keep theirs when they are renamed. The others get one from their name.
    var symbol: String {
        if let use { return use.symbol }
        let symbols = [
            ("bed", "bed.double.fill"), ("sleep", "moon.zzz.fill"), ("night", "moon.fill"),
            ("leave", "figure.walk.departure"), ("home", "house.fill"),
            ("focus", "scope"), ("workout", "dumbbell.fill"), ("movie", "film.fill"),
        ]
        return symbols.first { name.localizedCaseInsensitiveContains($0.0) }?.1 ?? "sparkles"
    }
}

private extension EverydayScene {
    var symbol: String {
        switch self {
        case .arrive: "house.fill"
        case .leave: "figure.walk.departure"
        case .bedtime: "moon.zzz.fill"
        case .kidsBedtime: "bed.double.fill"
        case .movie: "film.fill"
        case .workout: "dumbbell.fill"
        case .dinner: "fork.knife"
        case .work: "briefcase.fill"
        }
    }
}
