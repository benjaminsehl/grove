import simd

/// Where a camera hangs on the house, in metres as in `HouseOrbit`, and which way it faces.
struct CameraSpot: Equatable {
    let place: SIMD3<Float>
    let facing: SIMD2<Float>

    /// Nil for a camera whose spot isn't known.
    static func spot(of camera: Camera) -> CameraSpot? { all[camera.name.lowercased()] }
}
