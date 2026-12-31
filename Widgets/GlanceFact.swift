import AppIntents

/// What a round Lock Screen widget shows.
enum GlanceFact: String, AppEnum {
    case lights, door, temperature

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Fact"
    static let caseDisplayRepresentations: [GlanceFact: DisplayRepresentation] = [
        .lights: "Rooms Lit", .door: "Door", .temperature: "Temperature",
    ]
}
