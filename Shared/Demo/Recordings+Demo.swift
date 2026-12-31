import Foundation

extension Recordings {
    /// Two days of made-up comings and goings, always just as long ago.
    static func demo(at now: Date) -> Recordings {
        let seen: [(camera: Camera.ID, kind: CameraEvent.Kind, minutesAgo: Double, seconds: Double)] = [
            ("porch.camera", .person, 1540, 30),
            ("hall.camera", .ring, 1475, 15),
            ("backyard.camera", .animal, 1130, 50),
            ("porch.camera", .person, 655, 25),
            ("hall.camera", .person, 610, 40),
            ("porch.camera", .package, 312, 20),
            ("hall.camera", .ring, 308, 15),
            ("porch.camera", .vehicle, 95, 35),
            ("porch.camera", .person, 93, 45),
            ("backyard.camera", .animal, 64, 60),
            ("hall.camera", .person, 41, 30),
            ("porch.camera", .animal, 18, 40),
            ("porch.camera", .person, 7, 30),
        ]
        let events = seen.map { event in
            let time = DateInterval(start: now - event.minutesAgo * 60, duration: event.seconds)
            return CameraEvent(
                id: "\(event.camera).\(event.minutesAgo)", camera: event.camera, kind: event.kind, time: time,
                path: event.kind == .person ? walk(during: time) : []
            )
        }
        let start = now - 48 * 3600
        return Recordings(
            starts: ["porch.camera": start, "hall.camera": start, "backyard.camera": start],
            modes: ["porch.camera": .sound, "hall.camera": .picture, "backyard.camera": .sound], events: events
        )
    }

    /// From the left of the picture to its right.
    private static func walk(during time: DateInterval) -> [Sighting] {
        [0, 0.5, 1].map { part in
            Sighting(time: time.start + time.duration * part, box: CGRect(x: 0.1 + 0.6 * part, y: 0.35, width: 0.14, height: 0.4))
        }
    }
}
