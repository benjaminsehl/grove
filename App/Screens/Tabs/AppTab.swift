import SwiftUI

/// One part of the app, in the order of the tab bar.
enum AppTab: CaseIterable, Identifiable {
    case home, cameras, climate, media

    var id: Self { self }

    /// Read aloud by VoiceOver, because the bar shows only icons.
    var name: String {
        switch self {
        case .home: "Home"
        case .cameras: "Cameras"
        case .climate: "Climate"
        case .media: "Media"
        }
    }

    /// Shown large, with the name, when someone who uses very large text holds a finger on the tab.
    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .cameras: "video.fill"
        case .climate: "thermometer.medium"
        case .media: "play.circle.fill"
        }
    }

    @ViewBuilder
    var screen: some View {
        switch self {
        case .home: HomeView()
        case .cameras: CamerasView()
        case .climate: ClimateView()
        case .media: MediaView()
        }
    }
}
