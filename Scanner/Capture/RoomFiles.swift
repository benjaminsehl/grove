import Foundation
import RoomPlan

/// Writes a scanned room's files.
nonisolated struct RoomFiles {
    let folder: URL

    /// Saves each file on its own, because RoomPlan often refuses to save its raw data. Returns nil for the room if it
    /// couldn't be built and saved.
    @concurrent
    func save(_ data: CapturedRoomData) async -> (room: CapturedRoom?, problems: [String]) {
        var steps = SaveSteps()
        await steps.run("raw.json") { try write(data, to: "raw.json") }
        guard let room = await steps.run("building the room", {
            try await RoomBuilder(options: [.beautifyObjects]).capturedRoom(from: data)
        }) else { return (nil, steps.problems) }
        let saved: Void? = await steps.run("room.json") { try write(room, to: "room.json") }
        let model: Void? = await steps.run("room.usdz") {
            try room.export(to: folder.appending(path: "room.usdz"), exportOptions: .parametric)
        }
        await steps.run("room-mesh.usdz") {
            try room.export(to: folder.appending(path: "room-mesh.usdz"), exportOptions: .mesh)
        }
        return (saved == nil && model == nil ? nil : room, steps.problems)
    }

    private func write(_ value: some Encodable, to name: String) throws {
        try ScanJSON.encode(value).write(to: folder.appending(path: name))
    }
}
