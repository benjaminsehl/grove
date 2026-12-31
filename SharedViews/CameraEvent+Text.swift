extension CameraEvent.Kind {
    var name: String {
        switch self {
        case .person: "Person"
        case .vehicle: "Car"
        case .animal: "Animal"
        case .package: "Package"
        case .ring: "Doorbell"
        }
    }
}
