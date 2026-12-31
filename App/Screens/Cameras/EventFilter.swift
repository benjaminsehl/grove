import Foundation

/// Which kinds of events the timeline leaves out. It stays that way on this device.
struct EventFilter: RawRepresentable, Equatable {
    static let key = "hiddenCameraEvents"

    private(set) var hidden: Set<CameraEvent.Kind> = []

    init() {}

    init?(rawValue: String) {
        hidden = Set(rawValue.split(separator: " ").compactMap { CameraEvent.Kind(rawValue: String($0)) })
    }

    var rawValue: String { hidden.map(\.rawValue).sorted().joined(separator: " ") }

    func shows(_ kind: CameraEvent.Kind) -> Bool { !hidden.contains(kind) }

    mutating func show(_ kind: CameraEvent.Kind, _ isShown: Bool) {
        if isShown { hidden.remove(kind) } else { hidden.insert(kind) }
    }
}
