import Foundation
import Testing

@testable import Scanner

struct DepthCheckTests {
    @Test func `shares are averaged over the pictures`() {
        var check = DepthCheck()
        check.add(Data([2, 2, 1, 0]))
        check.add(Data([2, 0, 0, 0]))

        #expect(check.pictures == 2)
        #expect(check.high == 0.375)
        #expect(check.medium == 0.125)
    }

    @Test func `a picture without depth isn't counted`() {
        var check = DepthCheck()
        check.add(Data())

        #expect(check == DepthCheck())
    }
}
