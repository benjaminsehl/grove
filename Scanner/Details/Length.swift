/// A length from a tape measure.
nonisolated struct Length: Equatable, Sendable {
    var inches: Double

    init(inches: Double) {
        self.inches = inches
    }

    /// Nil when nothing was typed.
    init?(feet: Double?, inches: Double?, eighths: Int) {
        guard feet != nil || inches != nil || eighths > 0 else { return nil }
        self.inches = (feet ?? 0) * 12 + (inches ?? 0) + Double(eighths) / 8
    }

    var metres: Double { inches * 0.0254 }

    /// Whole feet, whole inches and eighths of an inch, the way a tape reads.
    var parts: (feet: Int, inches: Int, eighths: Int) {
        let eighths = Int((inches * 8).rounded())
        return (eighths / 96, eighths % 96 / 8, eighths % 8)
    }

    /// Such as 14′ 3½″.
    var text: String {
        let (feet, inches, eighths) = parts
        let fraction = Self.fractions[eighths]
        let small = inches == 0 && eighths > 0 ? fraction + "″" : "\(inches)\(fraction)″"
        return feet == 0 ? small : "\(feet)′ \(small)"
    }

    static let fractions = ["", "⅛", "¼", "⅜", "½", "⅝", "¾", "⅞"]
}

/// Saved in inches, as typed, and in metres, as the 3D scenes use.
nonisolated extension Length: Codable {
    private enum CodingKeys: CodingKey { case inches, metres }

    init(from decoder: any Decoder) throws {
        inches = try decoder.container(keyedBy: CodingKeys.self).decode(Double.self, forKey: .inches)
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(inches, forKey: .inches)
        try values.encode((metres * 10_000).rounded() / 10_000, forKey: .metres)
    }
}
