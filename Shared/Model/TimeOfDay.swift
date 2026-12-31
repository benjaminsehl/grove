import Foundation

/// The parts of a day that call for different light.
enum TimeOfDay: CaseIterable, Sendable {
    case morning, day, evening, late, night

    /// The same parts as Home Assistant's own lighting in this house: evening starts half an hour before sunset, but
    /// by seven in summer. Young children go to bed sooner, and light keeps them awake more, so their rooms are ahead.
    init(at date: Date, sunset: Date?, forChildren: Bool = false, calendar: Calendar = .current) {
        func minutes(_ date: Date) -> Int {
            calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        }
        let dusk = min(sunset.map { minutes($0) - 30 } ?? 18 * 60, forChildren ? 17 * 60 : 19 * 60)
        let late = forChildren ? 18 * 60 + 30 : 20 * 60 + 30
        let night = forChildren ? 19 * 60 + 30 : 22 * 60 + 30
        let now = minutes(date)
        self = if now < 6 * 60 + 30 || now >= night { .night }
            else if now >= late { .late }
            else if now >= dusk { .evening }
            else if now < 8 * 60 { .morning }
            else { .day }
    }

    /// The white for lights that can choose one.
    var color: LightColor {
        switch self {
        case .morning, .evening: .warm
        case .day: .neutral
        case .late, .night: .candle
        }
    }
}
