import SwiftUI

/// Apple's mark, which leads to the sources of its weather. Apple asks for both wherever its weather is used.
struct WeatherCredit: View {
    @Environment(AppleWeather.self) private var weather: AppleWeather?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let credit = weather?.attribution {
            Link(destination: credit.legalPageURL) {
                AsyncImage(url: scheme == .dark ? credit.combinedMarkDarkURL : credit.combinedMarkLightURL) { mark in
                    mark.resizable().scaledToFit()
                } placeholder: {
                    Text(credit.serviceName).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(height: 14)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityLabel(credit.serviceName)
        }
    }
}
