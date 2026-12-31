import SwiftUI

extension CameraEvent.Kind {
    var symbol: String {
        switch self {
        case .person: "figure.walk"
        case .vehicle: "car.fill"
        case .animal: "pawprint.fill"
        case .package: "shippingbox.fill"
        case .ring: "bell.fill"
        }
    }

    /// People matter most.
    var color: Color { self == .person || self == .ring ? .glow : .window }
}
