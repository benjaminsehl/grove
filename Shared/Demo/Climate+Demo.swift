import Foundation

extension Climate {
    /// Made-up temperatures that are coolest before dawn and end at what the heater measures now.
    func demoTemperatures(from start: Date, to end: Date) -> [TemperatureReading] {
        guard let current else { return [] }
        func curve(_ time: Date) -> Double {
            let hours = time.timeIntervalSince(start) / 3600
            return -cos((hours - 5) / 24 * 2 * .pi) + 0.25 * sin(hours / 5 * 2 * .pi)
        }
        let offset = current - curve(end)
        return (Array(stride(from: start, to: end, by: 10 * 60)) + [end]).map { time in
            TemperatureReading(time: time, degrees: ((curve(time) + offset) * 10).rounded() / 10)
        }
    }
}
