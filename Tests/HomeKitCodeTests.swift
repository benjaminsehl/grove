import Testing
@testable import Home

struct HomeKitCodeTests {
    @Test func `a code can be typed with or without dashes`() {
        #expect(HomeKitCode(text: "12345679")?.dashed == "123-45-679")
        #expect(HomeKitCode(text: "123-45-679")?.digits == "12345679")
        #expect(HomeKitCode(text: "1234567") == nil)
        #expect(HomeKitCode(text: "SN12345679") == nil)
    }

    @Test func `the camera takes labels, but not dates or serial numbers`() {
        #expect(HomeKitCode(label: "123-45-679")?.digits == "12345679")
        #expect(HomeKitCode(label: "1234\n5679")?.digits == "12345679")
        #expect(HomeKitCode(label: "2026-12-29") == nil)
        #expect(HomeKitCode(label: "12-345-679") == nil)
    }

    @Test func `a square code holds the digits, with zeros in front`() {
        // A bridge that is reached over the network, with the setup ID 1QJ8.
        let payload = String(UInt64(2) << 31 | 1 << 28 | 3_145_154, radix: 36, uppercase: true)
        let square = "X-HM://" + String(repeating: "0", count: 9 - payload.count) + payload + "1QJ8"
        #expect(HomeKitCode(square: square)?.dashed == "031-45-154")
        #expect(HomeKitCode(square: "https://example.com") == nil)
        #expect(HomeKitCode(square: "X-HM://00") == nil)
    }
}
