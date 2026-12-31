/// Where the house is, to about a kilometre. The weather needs no more, and nobody else should know more.
struct HousePlace: Equatable, Sendable {
    let latitude, longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = (latitude * 100).rounded() / 100
        self.longitude = (longitude * 100).rounded() / 100
    }
}
