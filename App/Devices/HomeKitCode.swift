import Foundation

/// The eight digits on a HomeKit label, read from what someone types or the camera sees.
struct HomeKitCode: Equatable, Sendable {
    static let length = 8
    private static let scheme = "X-HM://"
    /// How many characters after the scheme hold the code. A setup ID follows them.
    private static let payloadLength = 9

    let digits: String

    /// Labels have the digits as 123-45-678, or as 1234 over 5678. Text with anything else in it isn't a code.
    init?(text: String) {
        let digits = text.filter { $0.isASCII && $0.isNumber }
        guard digits.count == Self.length, text.allSatisfy({ $0.isNumber || $0 == "-" || $0.isWhitespace }) else { return nil }
        self.digits = digits
    }

    /// Only the ways a label is printed, because a camera also sees dates and serial numbers.
    init?(label: String) {
        guard label.wholeMatch(of: /\d{3}-\d{2}-\d{3}|\d{4}\s?\d{4}/) != nil else { return nil }
        self.init(text: label)
    }

    /// A label's square code holds the number in its lowest 27 bits, in base 36.
    init?(square: String) {
        guard square.uppercased().hasPrefix(Self.scheme) else { return nil }
        let payload = square.dropFirst(Self.scheme.count).prefix(Self.payloadLength)
        guard payload.count == Self.payloadLength, let value = UInt64(payload, radix: 36) else { return nil }
        let number = String(value & (1 << 27 - 1))
        guard number.count <= Self.length else { return nil }
        digits = String(repeating: "0", count: Self.length - number.count) + number
    }

    /// The way Home Assistant wants it.
    var dashed: String { "\(digits.prefix(3))-\(digits.dropFirst(3).prefix(2))-\(digits.suffix(3))" }
}
