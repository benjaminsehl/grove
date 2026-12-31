import Foundation

extension Date {
    /// Reads a time such as "2026-01-31T18:30:00.25+00:00". Home Assistant leaves out the fraction when it is
    /// exactly zero.
    init?(homeAssistantText text: String) {
        let style = Date.ISO8601FormatStyle(timeZoneSeparator: .colon)
        let precise = style.year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon)
        guard let date = (try? precise.parse(text)) ?? (try? style.parse(text)) else { return nil }
        self = date
    }
}
