import CoreGraphics
import Foundation
import Testing
@testable import Home

@MainActor
struct HouseOrbitTests {
    private let front = CameraSpot(place: [7.9, -13.5, 3.1], facing: [0, -1])
    private let back = CameraSpot(place: [6.6, 0.2, 2.5], facing: [0, 1])
    private let view = CGSize(width: 390, height: 600)

    @Test func `it starts at the back, with the whole house in view`() {
        let orbit = HouseOrbit()
        #expect(orbit.sees(back))
        #expect(!orbit.sees(front))
        for spot in [front, back] {
            #expect(CGRect(origin: .zero, size: view).contains(orbit.point(of: spot.place, in: view)))
        }
    }

    @Test func `it turns to a camera on the other side by itself, and then rests`() {
        let orbit = HouseOrbit()
        orbit.show(front)
        var steps = 0
        while orbit.step(1 / 60), steps < 600 { steps += 1 }
        #expect(steps < 600)
        #expect(orbit.sees(front))
        orbit.show(front)
        #expect(orbit.goal == nil)
    }

    @Test func `what is on the right moves right when a finger drags it there`() {
        let orbit = HouseOrbit(), place = front.place
        // Nearer to the eye than the middle, once it is seen from the front.
        orbit.show(front)
        while orbit.step(1 / 60) {}
        let before = orbit.point(of: place, in: view)
        orbit.drag(by: CGSize(width: 40, height: 0))
        #expect(orbit.point(of: place, in: view).x > before.x)
        orbit.release()
        #expect(!orbit.isHeld)
    }

    @Test func `daylight always adds up to one, and goes by the sun`() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day = Date(timeIntervalSince1970: 0)
        func light(_ hour: Double) -> Daylight {
            Daylight(at: day + hour * 3600, sunrise: day + 7 * 3600, sunset: day + 19 * 3600, calendar: calendar)
        }
        for hour in stride(from: 0.0, to: 24, by: 0.1) {
            let light = light(hour)
            #expect(abs(light.day + light.dusk + light.night - 1) < 0.0001)
        }
        #expect(light(13).day == 1)
        #expect(light(2).night == 1)
        #expect(light(19).dusk > 0.9)
    }
}
