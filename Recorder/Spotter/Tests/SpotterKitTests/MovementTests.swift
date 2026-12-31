import Testing
@testable import SpotterKit

struct MovementTests {
    private func picture(_ brightness: (Int, Int) -> Float) -> GreyPicture {
        GreyPicture(cells: (0..<GreyPicture.rows).flatMap { row in (0..<GreyPicture.columns).map { brightness($0, row) } })
    }

    @Test func aHandInTheCorner() throws {
        let still = picture { _, _ in 60 }
        let moved = picture { x, y in x < 8 && y < 4 ? 90 : 60 }
        let movement = try #require(Movement(from: still, to: moved))
        #expect(movement.share == 32.0 / 2304)
        #expect(movement.x == 4.0 / 64)
        #expect(movement.y == 2.0 / 36)
    }

    @Test func noiseCloudsAndLampsAreNotMovement() {
        let still = picture { _, _ in 60 }
        #expect(Movement(from: still, to: picture { x, y in 60 + Float((x + y) % 5) - 2 }) == nil)
        #expect(Movement(from: still, to: picture { _, _ in 75 }) == nil)
        #expect(Movement(from: still, to: picture { x, _ in 60 + Float(x) * 2 }) == nil)
    }
}
