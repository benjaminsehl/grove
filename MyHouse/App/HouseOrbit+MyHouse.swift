extension HouseOrbit {
    /// The middle of the house, which it turns around.
    static let middle = SIMD3<Float>(7, -4, 2.5)
    /// Where the car stands when it isn't in a garage: across, toward the back, and which way it points in radians.
    static let parking = SIMD3<Float>(-3, -5, 0)
    /// The corners of the property. Outside of them the ground fades out.
    static let lot: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (
        [-8, 5, 0, 0], [18, 5, 0, 0], [18, -13, 0, 0], [-8, -13, 0, 0]
    )
}
