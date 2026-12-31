import Foundation
import Testing

@testable import Scanner

struct LengthTests {
    @Test(arguments: [
        (171.5, "14′ 3½″"), (7, "7″"), (0.125, "⅛″"), (24, "2′ 0″"), (12.75, "1′ ¾″"), (11.99, "1′ 0″"),
    ])
    func `reads like a tape`(inches: Double, text: String) {
        #expect(Length(inches: inches).text == text)
    }

    @Test func `is made from what was typed`() {
        #expect(Length(feet: 14, inches: 3, eighths: 4) == Length(inches: 171.5))
        #expect(Length(feet: nil, inches: 171.5, eighths: 0) == Length(inches: 171.5))
        #expect(Length(feet: nil, inches: nil, eighths: 0) == nil)
    }

    @Test func `is saved in inches and metres`() throws {
        let data = try JSONEncoder().encode(Length(inches: 100))
        #expect(try JSONDecoder().decode([String: Double].self, from: data) == ["inches": 100, "metres": 2.54])
        #expect(try JSONDecoder().decode(Length.self, from: data) == Length(inches: 100))
    }
}
