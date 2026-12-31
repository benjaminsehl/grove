import Foundation
import Testing
@testable import Home

/// The light around the house, with the sun up from seven to seven.
struct HouseLightTests {
    private static let day = Date(timeIntervalSince1970: 0)

    private func light(_ hour: Double, _ outdoors: Outdoors? = nil) -> HouseLight {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day = Self.day
        return HouseLight(at: day + hour * 3600, sunrise: day + 7 * 3600, sunset: day + 19 * 3600, outdoors: outdoors, calendar: calendar)
    }

    @Test func `the sun goes from the east to the west`() {
        let morning = light(9).mix, noon = light(12.5).mix, evening = light(17).mix
        #expect(morning.morning.x > 0.5 && morning.evening.x == 0)
        #expect(noon.noon.x > noon.morning.x && noon.noon.x > noon.evening.x)
        #expect(evening.evening.x > 0.5 && evening.morning.x == 0)
    }

    @Test func `low sun is golden, and the setting sun is red`() {
        func warmth(_ sun: SIMD3<Float>) -> Float { sun.x / sun.z }
        #expect(warmth(light(18.2).mix.evening) > 2 * warmth(light(12.5).mix.noon))
        #expect(warmth(light(18.95).mix.evening) > warmth(light(18.2).mix.evening))
    }

    @Test func `night is dark and without sun`() {
        for hour in [0.0, 2, 5.5, 20.5, 23.9] {
            let light = light(hour)
            #expect(light.darkness == 1)
            #expect(light.mix.morning == .zero && light.mix.noon == .zero && light.mix.evening == .zero)
        }
    }

    @Test func `daylight indoors follows the sun and the clouds, and the night brings none`() {
        let noon = light(13).indoors
        #expect(abs(noon.max() - 1) < 0.03 && abs(noon.min() - 1) < 0.03)
        let gray = light(13, Outdoors(clouds: 1)).indoors
        #expect((0.6...0.8).contains(gray.max()))
        let dusk = light(19.4).indoors
        #expect(dusk.z > dusk.x * 1.4 && (0.05...0.3).contains(dusk.max()), "dusk is dim and blue")
        #expect(light(22).indoors == .zero)
    }

    @Test func `trees are bare in winter, and whenever snow lies`() {
        #expect(light(12).isBare)
        let july = HouseLight(at: Self.day + 190 * 86400, sunrise: nil, sunset: nil, outdoors: nil)
        #expect(!july.isBare)
        #expect(HouseLight(at: Self.day + 190 * 86400, sunrise: nil, sunset: nil, outdoors: Outdoors(isWhite: true)).isBare)
    }

    @Test func `pages are light while the sun is up`() {
        #expect([8.0, 12, 18].allSatisfy { !light($0).isDark })
        #expect([5.0, 7, 19, 22].allSatisfy { light($0).isDark })
    }

    @Test func `the light never jumps`() {
        for minute in stride(from: 3.0, to: 24 * 60, by: 3) {
            let before = light((minute - 3) / 60), after = light(minute / 60)
            #expect(abs(after.darkness - before.darkness) < 0.08)
            #expect(abs(after.mix.sky.x - before.mix.sky.x) < 0.06)
            let suns = [\HouseLight.Mix.morning, \.noon, \.evening]
            #expect(suns.allSatisfy { abs(after.mix[keyPath: $0].x - before.mix[keyPath: $0].x) < 0.11 })
        }
    }

    @Test func `the light holds for a few minutes`() {
        #expect(light(9.01) == light(9.04))
        #expect(light(1) == light(2))
    }

    @Test func `clouds hide the sun`() {
        let gray = light(12.5, Outdoors(clouds: 1)).mix, rain = light(12.5, Outdoors(clouds: 1, falling: .rain)).mix
        #expect(gray.noon == .zero)
        #expect(rain.sky.y < gray.sky.y)
        #expect(light(18.2, Outdoors(clouds: 1)).redness == 0)
    }

    @Test func `words on the sky can be read`() {
        func brightness(_ color: SIMD3<Double>) -> Double { color.x * 0.21 + color.y * 0.72 + color.z * 0.07 }
        let weathers = [nil, Outdoors(clouds: 1), Outdoors(clouds: 1, falling: .snow, isWhite: true), Outdoors(clouds: 0.5)]
        for weather in weathers {
            for hour in stride(from: 0.0, to: 24, by: 0.25) {
                let light = light(hour, weather), sky = light.sky
                #expect([sky.top, sky.middle].allSatisfy { light.isDark ? brightness($0) < 0.4 : brightness($0) > 0.75 })
            }
        }
    }
}
