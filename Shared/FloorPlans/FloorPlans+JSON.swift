import Foundation

/// Reads `MyHouse/floor-plans.json`.
extension FloorPlans {
    init(json: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: json)
        let floors = file.floors.values.map(\.plan)
        let house = file.floors["Main floor"]?.rooms.map(\.rect) ?? []
        plans = floors + [file.site.plan(around: house)]
    }

    private struct File: Decodable {
        let floors: [String: Level]
        let site: Site
    }

    /// A wall, a window, a room, or an extra part of the room it names.
    private struct Box: Decodable {
        let name: String?
        let room: String?
        let x, y, w, d: CGFloat
        var rect: CGRect { CGRect(x: x, y: y, width: w, height: d) }
    }

    private struct Level: Decodable {
        let rooms: [Box]
        let walls: [Box]
        let windows: [Box]
        let extra_room_parts: [Box]?

        var plan: FloorPlan {
            FloorPlan(
                spaces: rooms.map { room in
                    let parts = (extra_room_parts ?? []).filter { $0.room == room.name }
                    return FloorPlan.Space(name: room.name ?? "", outlines: ([room.rect] + parts.map(\.rect)).map(\.corners))
                },
                walls: walls.map(\.rect),
                windows: windows.map(\.rect),
                ground: []
            )
        }
    }

    private struct Site: Decodable {
        let areas: [Area]
        /// Such as a garage or a shed.
        let buildings: [Box]?

        struct Area: Decodable {
            /// What Home Assistant calls it, for a part of the garden that is a room there.
            let room: String?
            let polygon: [[CGFloat]]
            var outline: FloorPlan.Outline { polygon.map { CGPoint(x: $0[0], y: $0[1]) } }
        }

        func plan(around house: [CGRect]) -> FloorPlan {
            FloorPlan(
                spaces: Dictionary(grouping: areas.filter { $0.room != nil }) { $0.room ?? "" }.sorted { $0.key < $1.key }
                    .map { FloorPlan.Space(name: $0.key, outlines: $0.value.map(\.outline)) },
                walls: house.map { $0.insetBy(dx: -0.5, dy: -0.5) } + (buildings ?? []).map(\.rect),
                windows: [],
                ground: areas.filter { $0.room == nil }.map(\.outline)
            )
        }
    }
}
