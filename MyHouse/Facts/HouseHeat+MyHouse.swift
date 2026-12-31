extension HouseHeat {
    /// Made up for a brick house with radiators. The forecast of another house is only right with numbers fitted to it.
    static let fit = Fit(
        lag: 70, radiators: 3.3, airToWalls: 0.18, airToOutside: 0.04, always: 0.8, sun: 1,
        wallsToAir: 0.004, wallsToOutside: 0.0014
    )
}
