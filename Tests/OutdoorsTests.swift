import Foundation
import Testing
@testable import Home

struct OutdoorsTests {
    private func outdoors(_ state: String, _ attributes: [String: JSONValue] = [:]) -> Outdoors {
        Outdoors(EntityState(state: state, attributes: attributes))
    }

    @Test func `measured snow lies until it is warm for long enough`() {
        func hours(_ count: Int, snow: Double = 0, rain: Double = 0, degrees: Double) -> [SnowCover.Hour] {
            Array(repeating: SnowCover.Hour(snow: snow, rain: rain, degrees: degrees), count: count)
        }
        let fallen = hours(6, snow: 1, degrees: -2)
        #expect(!SnowCover.lies(after: []))
        #expect(!SnowCover.lies(after: hours(2, snow: 0.2, degrees: -2)), "a few flakes")
        #expect(SnowCover.lies(after: fallen))
        #expect(SnowCover.lies(after: fallen + hours(100, degrees: -5)), "it stays while it freezes")
        #expect(!SnowCover.lies(after: fallen + hours(24, degrees: 4)))
        #expect(!SnowCover.lies(after: fallen + hours(8, rain: 3, degrees: 2)))
    }

    @Test func `the weather that is known better wins`() {
        var house = House.demo
        house.outdoors = Outdoors(clouds: 0)
        #expect(house.light(at: .now).falling == nil)
        #expect(house.light(at: .now, under: Outdoors(clouds: 1, falling: .snow)).falling == .snow)
    }

    @Test func `the place of the house is only roughly known`() {
        #expect(HousePlace(latitude: 12.34567, longitude: -76.54321) == HousePlace(latitude: 12.35, longitude: -76.54))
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
