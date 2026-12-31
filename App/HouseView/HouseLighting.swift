import SwiftUI

extension EnvironmentValues {
    /// The light around the house right now.
    @Entry var houseLight = HouseLight(at: .now, sunrise: nil, sunset: nil, outdoors: nil)
}

/// Lets the whole app follow the light around the house: the pictures of it, and light or dark colors for the pages.
struct HouseLighting: ViewModifier {
    let house: House?
    @Environment(HouseStore.self) private var store
    @State private var weather = AppleWeather()
    @State private var now = Date.now
    /// The sun of the last house seen, so the app opens in the right colors before it has heard from the house.
    @AppStorage("lastSunrise") private var sunrise: Double?
    @AppStorage("lastSunset") private var sunset: Double?

    func body(content: Content) -> some View {
        let light = light
        content
            .environment(\.houseLight, light)
            .environment(weather)
            .preferredColorScheme(light.isDark ? .dark : .light)
            .onChange(of: house?.sunrise, initial: true) { sunrise = house?.sunrise?.timeIntervalSince1970 ?? sunrise }
            .onChange(of: house?.sunset, initial: true) { sunset = house?.sunset?.timeIntervalSince1970 ?? sunset }
            .task(id: ObjectIdentifier(store)) { await weather.follow(store) }
            .task {
                while !Task.isCancelled {
                    now = .now
                    try? await Task.sleep(for: .seconds(60))
                }
            }
    }

    private var light: HouseLight {
        #if DEBUG
        // Any light for screenshots: launch with `-demoHour 17.5 -demoWeather snow`.
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "demoHour") != nil || defaults.object(forKey: "demoWeather") != nil {
            let hour = defaults.object(forKey: "demoHour") == nil ? nil : defaults.double(forKey: "demoHour")
            let day = Calendar.current.startOfDay(for: now), sunrise = day + 7.8 * 3600, sunset = day + 16.8 * 3600
            return HouseLight(
                at: hour.map { day + $0 * 3600 } ?? now, sunrise: sunrise, sunset: sunset,
                outdoors: Outdoors(demo: defaults.string(forKey: "demoWeather"))
            )
        }
        #endif
        return house?.light(at: now, under: weather.outdoors) ?? HouseLight(
            at: now, sunrise: sunrise.map(Date.init(timeIntervalSince1970:)), sunset: sunset.map(Date.init(timeIntervalSince1970:)),
            outdoors: nil
        )
    }
}
