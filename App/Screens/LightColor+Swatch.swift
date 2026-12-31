import SwiftUI

extension LightColor {
    /// How the colour looks on screen.
    var swatch: Color {
        switch self {
        case .candle: Color(red: 1, green: 0.69, blue: 0.4)
        case .warm: Color(red: 1, green: 0.85, blue: 0.68)
        case .neutral: .white
        case .daylight: Color(red: 0.66, green: 0.78, blue: 1)
        case .red: Color(red: 1, green: 0.35, blue: 0.29)
        case .violet: Color(red: 0.6, green: 0.48, blue: 1)
        }
    }
}
