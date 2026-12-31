extension Camera {
    /// The bit in a camera's features that says it has video.
    private static let videoFeature = 2
    private static let kind = " camera"
    /// Ends the name of an entity that only adds video to a camera, as in "Porch Camera Live".
    private static let live = " live"

    /// Every camera once, named after its place: among cameras, "Porch Camera" is just "Porch".
    ///
    /// A camera paired through HomeKit only has pictures in Home Assistant, but quick ones. Its video is a second entity
    /// with the same name and room, and "Live" at the end. There can be a third, which starts sooner: one from Home
    /// Assistant's settings file, which has no room and isn't in the registry. A camera that got another name or room
    /// keeps its videos, as long as only one camera can be meant.
    static func all(
        among entities: [Registry.Entity], named name: (Registry.Entity) -> String, in room: (Registry.Entity) -> Room.ID?,
        registry: Registry, states: [String: EntityState]
    ) -> [Camera] {
        let named = entities.filter { $0.domain == "camera" }.map { entity in
            Camera(id: entity.entity_id, name: name(entity), isReachable: false, room: room(entity))
        }
        let videos = named.filter { $0.name.lowercased().hasSuffix(live) }
        let stills = named.filter { !videos.contains($0) }
        let complete = Set(states.filter { offersVideo($0.value) }.keys)
        let apart = pairs(of: stills, with: videos, complete: complete)
        let lone = videos.filter { video in !apart.values.contains(video) && !stills.contains { $0.isSame(as: video) } }
        let cameras = stills + lone
        let quick = unlisted(in: states, registry: registry).mapValues { place in
            owner(of: place, among: cameras, apart: apart, registry: registry)
        }
        return cameras.map { camera in
            let ways = quick.filter { $0.value == camera.id }.keys.sorted() + [apart[camera.id]?.id ?? camera.id]
            return Camera(
                id: camera.id, name: camera.place, isReachable: false,
                video: ways[0], otherVideo: ways.dropFirst().first, room: camera.room
            )
        }
    }

    /// The video of each camera that has it apart, by the camera's id. A `complete` camera has video of its own.
    private static func pairs(of cameras: [Camera], with videos: [Camera], complete: Set<Camera.ID>) -> [Camera.ID: Camera] {
        var pairs: [Camera.ID: Camera] = [:]
        for camera in cameras { pairs[camera.id] = videos.first { $0.isSame(as: camera) } }
        // The camera may have moved, or else got another name.
        let looser: [(Camera, Camera) -> Bool] = [
            { $0.hasPlace($1.place) },
            { $0.room != nil && $0.room == $1.room && !complete.contains($0.id) },
        ]
        for fits in looser {
            let left = cameras.filter { pairs[$0.id] == nil }
            for video in videos where !pairs.values.contains(video) {
                let owners = left.filter { fits($0, video) }
                let rivals = videos.filter { !pairs.values.contains($0) && owners.count == 1 && fits(owners[0], $0) }
                guard rivals == [video] else { continue }
                pairs[owners[0].id] = video
            }
        }
        return pairs
    }

    /// The camera that an unlisted video belongs to: by its name, by that of its other video, or by its room.
    private static func owner(
        of place: String, among cameras: [Camera], apart: [Camera.ID: Camera], registry: Registry
    ) -> Camera.ID? {
        if let camera = cameras.first(where: { $0.hasPlace(place) }) { return camera.id }
        if let camera = cameras.first(where: { apart[$0.id]?.hasPlace(place) ?? false }) { return camera.id }
        let rooms = registry.areas.filter { $0.name.lowercased() == place.lowercased() }.map(\.area_id)
        let inside = cameras.filter { $0.room.map(rooms.contains) ?? false }
        return inside.count == 1 ? inside[0].id : nil
    }

    /// The places in the names of the videos that only have a state, by id.
    private static func unlisted(in states: [String: EntityState], registry: Registry) -> [String: String] {
        let listed = Set(registry.entities.map(\.entity_id))
        return states.filter { $0.key.hasPrefix("camera.") && !listed.contains($0.key) }
            .compactMapValues { $0.friendlyName.flatMap(place(ofLive:)) }
    }

    private var place: String { name.without(ending: Self.live).without(ending: Self.kind) }

    private func isSame(as other: Camera) -> Bool {
        hasPlace(other.place) && room == other.room
    }

    private func hasPlace(_ other: String) -> Bool { place.lowercased() == other.lowercased() }

    /// "Porch" for "Porch Camera Live", also with more words behind it.
    private static func place(ofLive name: String) -> String? {
        let words = name.split(separator: " ")
        guard let end = words.lastIndex(where: { $0.lowercased() == "live" }), end > 0 else { return nil }
        return words[..<end].joined(separator: " ").without(ending: kind)
    }

    /// The name of a camera's device, when the camera's own says less.
    static func name(of entity: Registry.Entity, on device: Registry.Device?) -> String? {
        guard entity.domain == "camera", let device else { return nil }
        // Cameras often name themselves after their model, so a name someone gave the device says more.
        if entity.name?.isEmpty ?? true, let given = device.name_by_user, !given.isEmpty { return given }
        // UniFi names a camera's video after its quality, as in "High resolution channel".
        return entity.ownName?.hasSuffix("channel") == true ? device.name_by_user ?? device.name : nil
    }

    /// What Home Assistant follows for this camera.
    var entityIDs: [String] {
        [id] + videos.filter { $0 != id }
    }

    /// Only the pictures say whether the camera answers, because a video apart from them always claims to be there.
    func reading(_ states: [String: EntityState]) -> Camera {
        var camera = self
        camera.isReachable = states[id]?.isReachable ?? false
        let ways = videos.filter { states[$0].map(Self.hasVideo) ?? false }
        camera.video = ways.first
        camera.otherVideo = ways.dropFirst().first
        return camera
    }

    private static func hasVideo(_ entity: EntityState) -> Bool {
        entity.isReachable && offersVideo(entity)
    }

    private static func offersVideo(_ entity: EntityState) -> Bool {
        let features = entity.attributes["supported_features"]?.number.map { Int($0) } ?? 0
        return features & videoFeature != 0
    }
}

private extension String {
    /// Leaves the name alone when nothing else is in it.
    func without(ending: String) -> String {
        lowercased().hasSuffix(ending) && count > ending.count ? String(dropLast(ending.count)) : self
    }
}
