import simd

extension HouseLight {
    /// The colors behind the house from the top of the screen to the bottom, each as red, green and blue.
    struct Sky: Equatable, Sendable {
        var top, middle, bottom: SIMD3<Double>

        fileprivate func mixed(with other: Sky, _ share: Double) -> Sky {
            func mix(_ from: SIMD3<Double>, _ to: SIMD3<Double>) -> SIMD3<Double> { from + (to - from) * share }
            return Sky(top: mix(top, other.top), middle: mix(middle, other.middle), bottom: mix(bottom, other.bottom))
        }

        fileprivate static let clear = Sky(top: [0.81, 0.88, 0.94], middle: [0.90, 0.93, 0.95], bottom: [0.93, 0.94, 0.93])
        fileprivate static let gray = Sky(top: [0.76, 0.80, 0.83], middle: [0.85, 0.87, 0.89], bottom: [0.89, 0.90, 0.92])
        fileprivate static let golden = Sky(top: [0.80, 0.85, 0.92], middle: [0.95, 0.90, 0.84], bottom: [0.97, 0.89, 0.79])
        fileprivate static let red = Sky(top: [0.19, 0.22, 0.38], middle: [0.38, 0.32, 0.46], bottom: [0.56, 0.38, 0.38])
        fileprivate static let dim = Sky(top: [0.17, 0.20, 0.26], middle: [0.23, 0.26, 0.32], bottom: [0.27, 0.29, 0.34])
        fileprivate static let night = Sky(top: [0.06, 0.07, 0.08], middle: [0.06, 0.07, 0.08], bottom: [0.06, 0.07, 0.08])
        /// Snow lights the clouds up a little.
        fileprivate static let white = Sky(top: [0.08, 0.10, 0.13], middle: [0.07, 0.09, 0.11], bottom: [0.06, 0.08, 0.10])
    }

    /// It is dark whenever the pages are, so words on it can always be read.
    var sky: Sky {
        guard isDark else { return Sky.clear.mixed(with: .gray, clouds).mixed(with: .golden, redness) }
        return Sky.dim.mixed(with: .red, redness).mixed(with: mix.isWhite ? .white : .night, max((darkness - 0.3) / 0.7, 0))
    }
}
