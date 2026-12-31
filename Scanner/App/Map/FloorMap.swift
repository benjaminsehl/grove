import CoreGraphics
import Foundation

/// A finished picture of one floor from above, shared with the Home app, and the light each room adds to it.
/// Places run from 0 to 1 across the picture.
struct FloorMap: Decodable, Equatable {
    struct Space: Decodable, Equatable, Identifiable {
        struct Glow: Decodable, Equatable {
            let file: String
            let frame: CGRect
        }

        let name: String
        let outlines: [[CGPoint]]
        /// The middle of the room's name.
        let label: CGPoint
        let glows: [Glow]?

        var id: String { name }

        var frame: CGRect {
            outlines.joined().reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        }

        /// The room it shows. The picture says "Basement Landing" and "Bedroom" where the list says "Landing" and
        /// "Primary Bedroom".
        func room(in rooms: [String]) -> String? {
            Building.Floor(name: "", rooms: rooms).room(named: name)
        }
    }

    let size: CGSize
    private(set) var spaces: [Space]
    private(set) var folder = URL(filePath: "/")

    private enum CodingKeys: CodingKey { case size, spaces }

    init(folder: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: folder.appending(path: "floor.json")))
        self.folder = folder
    }

    /// The part of the picture with the house in it, without most of the garden around it.
    var house: CGRect {
        spaces.map(\.frame).reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -0.04, dy: -0.04)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    /// The picture for a floor of the house, or nil when there isn't one.
    static func showing(_ floor: String, of building: String) -> FloorMap? {
        let folders = ["Main floor": "main", "Upstairs": "upstairs", "Basement": "basement"]
        guard building == Building.home.name, let name = folders[floor],
            let folder = Bundle.main.resourceURL?.appending(path: "Floors").appending(path: name)
        else { return nil }
        var map = try? FloorMap(folder: folder)
        // The garden is in the picture, but it is no room of this floor.
        map?.spaces.removeAll { $0.name == "Backyard" }
        return map
    }
}
