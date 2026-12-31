import Foundation

extension LightState {
    /// Off, On, how bright it is, or Offline.
    var text: String {
        switch self {
        case .off: "Off"
        case .on(let brightness?): brightness.formatted(.percent.precision(.fractionLength(0)))
        case .on(nil): "On"
        case .unreachable: "Offline"
        }
    }
}
