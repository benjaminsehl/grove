import SwiftUI

/// An app by its name, on the color that goes with it.
struct AppPlate: View {
    let app: ScreenApp

    var body: some View {
        Text(app.name)
            .font(.system(size: 60, weight: .bold))
            .minimumScaleFactor(0.1)
            .lineLimit(1)
            .foregroundStyle(app.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(app.paper)
            .accessibilityHidden(true)
    }
}

private extension ScreenApp {
    var paper: Color {
        switch self {
        case .netflix, .appleTV: .black
        case .primeVideo: Color(red: 0.03, green: 0.47, blue: 1)
        case .youTube, .infuse: .white
        case .disney: Color(red: 0.04, green: 0.10, blue: 0.29)
        case .crave: Color(red: 0.01, green: 0.03, blue: 0.20)
        case .plex: Color(red: 0.12, green: 0.13, blue: 0.14)
        case .xbox: Color(red: 0.06, green: 0.49, blue: 0.06)
        }
    }

    var ink: Color {
        switch self {
        case .youTube, .infuse: .black
        default: .white
        }
    }
}

#Preview {
    AppPlate(app: .disney).frame(height: 230)
}
