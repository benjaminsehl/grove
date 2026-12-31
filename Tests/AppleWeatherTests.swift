import Testing
import WeatherKit
@testable import Home

struct AppleWeatherTests {
    @Test func `thunder without rain leaves the windows dry`() {
        #expect(Outdoors.Falling(.thunderstorms, isWet: false) == nil)
        #expect(Outdoors.Falling(.thunderstorms, isWet: true) == .heavyRain)
        #expect(Outdoors.Falling(.snow, isWet: true) == .snow)
        #expect(Outdoors.Falling(.drizzle, isWet: true) == .rain)
        #expect(Outdoors.Falling(.cloudy, isWet: false) == nil)
    }
}
