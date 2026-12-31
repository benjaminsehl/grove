import Foundation
import Testing
@testable import Home

struct OutdoorsTests {
    private func outdoors(_ state: String, _ attributes: [String: JSONValue] = [:]) -> Outdoors {
        Outdoors(EntityState(state: state, attributes: attributes))
    }

    @Test func `reads the weather`() {
        let snow = outdoors("snowy", ["temperature": .number(-3), "cloud_coverage": .number(80)])
        #expect(snow.degrees == -3)
        #expect(snow.falling == .snow)
        #expect(snow.clouds == 1)
        #expect(outdoors("pouring").falling == .heavyRain)
        #expect(outdoors("fog").isFoggy == true)
        #expect(outdoors("clear-night").clouds == 0)
        #expect(outdoors("partlycloudy", ["cloud_coverage": .number(60)]).clouds == 0.6)
        #expect(outdoors("unavailable") == Outdoors(isFoggy: false))
    }

    private static let start = Date(timeIntervalSince1970: 0)

    private func lies(_ spells: [(hour: Double, falling: Outdoors.Falling?, degrees: Double)], at hour: Double) -> Bool {
        SnowCover.lies(
            after: spells.map { SnowCover.Spell(start: Self.start + $0.hour * 3600, falling: $0.falling, degrees: $0.degrees) },
            at: Self.start + hour * 3600
        )
    }

    @Test func `snow stays while it is cold`() {
        #expect(!lies([(0, .snow, -2)], at: 1))
        #expect(lies([(0, .snow, -2)], at: 4))
        #expect(lies([(0, .snow, -2), (6, nil, -5)], at: 150))
    }

    @Test func `snow melts in warm air and rain`() {
        #expect(!lies([(0, .snow, -2), (6, nil, 6)], at: 20))
        #expect(!lies([(0, .snow, -2), (6, .rain, 4)], at: 14))
        #expect(!lies([(0, .snow, 4)], at: 10))
        #expect(!lies([], at: 10))
    }
}
