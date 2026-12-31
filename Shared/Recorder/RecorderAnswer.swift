import Foundation

/// What the recorder answers. Its times are milliseconds since 1970.
enum RecorderAnswer {
    struct Recorded: Decodable, Equatable {
        /// The recorder's own name for the camera.
        let name: String
        /// 0 while nothing is recorded yet.
        let start: Double
        let end: Double
        /// A recorder that can't change it leaves it out.
        var mode: String?
        /// Who sleeps there, when it looks for naps.
        var child: String?

        var recordingMode: RecordingMode? { mode.flatMap(RecordingMode.init) }

        /// The one that means this camera. The recorder's names come from its settings, as in "PORCH". A camera that was
        /// given another name is still the only one in its room.
        static func match(for camera: Camera, in recorded: [Recorded], among cameras: [Camera]) -> Recorded? {
            if let same = recorded.first(where: { $0.name.plain == camera.name.plain }) { return same }
            guard let room = camera.room, cameras.filter({ $0.room == room }).count == 1 else { return nil }
            return recorded.first { recorded in
                recorded.name.plain == room.plain && !cameras.contains { $0.name.plain == recorded.name.plain }
            }
        }
    }

    struct Moment: Decodable, Equatable {
        let id: String
        let camera: String
        let kind: String
        let start: Double
        let end: Double
        /// Each has a time, then the left, top, width and height as parts of the picture.
        var path: [[Double]]?

        /// Nil for a kind that this app doesn't know yet.
        func event(on camera: Camera.ID) -> CameraEvent? {
            CameraEvent.Kind(rawValue: kind).map { kind in
                CameraEvent(
                    id: id, camera: camera, kind: kind, time: DateInterval(milliseconds: start, to: end),
                    path: (path ?? []).compactMap(Self.sighting)
                )
            }
        }

        private static func sighting(_ numbers: [Double]) -> Sighting? {
            guard numbers.count == 5 else { return nil }
            return Sighting(
                time: Date(timeIntervalSince1970: numbers[0] / 1000),
                box: CGRect(x: numbers[1], y: numbers[2], width: numbers[3], height: numbers[4])
            )
        }
    }

    struct Sleep: Decodable, Equatable {
        let asleep: Double
        /// Left out while the child sleeps.
        var woke: Double?
        let slept: Double

        var nap: Nap {
            Nap(
                asleep: Date(timeIntervalSince1970: asleep / 1000), woke: woke.map { Date(timeIntervalSince1970: $0 / 1000) },
                slept: slept / 1000
            )
        }
    }

    struct Timeline: Decodable, Equatable {
        /// Each has a start and an end.
        let stretches: [[Double]]

        var recorded: [DateInterval] {
            stretches.filter { $0.count == 2 }.map { DateInterval(milliseconds: $0[0], to: $0[1]) }
        }
    }

    struct Film: Decodable, Equatable {
        let start: Double
        let end: Double
        /// Its path among the camera's files.
        let file: String

        var time: DateInterval { DateInterval(milliseconds: start, to: end) }
    }
}

extension DateInterval {
    init(milliseconds start: Double, to end: Double) {
        self.init(start: Date(timeIntervalSince1970: start / 1000), duration: max(0, end - start) / 1000)
    }
}

private extension String {
    /// Only its letters and digits, in small letters.
    var plain: String { lowercased().filter { $0.isLetter || $0.isNumber } }
}
