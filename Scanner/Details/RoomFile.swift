import Foundation
import Observation
import OSLog

/// One room's details, saved as they change.
@MainActor
@Observable
final class RoomFile {
    let place: Place
    let library: ScanLibrary
    var details: RoomDetails {
        didSet { if details != oldValue { save() } }
    }
    /// Why the last change didn't save.
    var problem: String?

    private let folder: URL
    private var file: URL { folder.appending(path: "details.json") }

    init(place: Place, library: ScanLibrary) {
        self.place = place
        self.library = library
        folder = library.detailsFolder(for: place)
        details = Self.details(of: place, in: library)
    }

    /// The saved details with the room's list added.
    static func details(of place: Place, in library: ScanLibrary) -> RoomDetails {
        let file = library.detailsFolder(for: place).appending(path: "details.json")
        var details = (try? ScanJSON.decode(RoomDetails.self, from: Data(contentsOf: file))) ?? RoomDetails()
        details.suggest(WantedRoom.at(place))
        return details
    }

    func url(of photo: DetailPhoto) -> URL { folder.appending(path: photo.file) }

    func thing(_ id: Thing.ID) -> Thing? { details.things.first { $0.id == id } }

    func change(_ id: Thing.ID, _ change: (inout Thing) -> Void) {
        guard let index = details.things.firstIndex(where: { $0.id == id }) else { return }
        change(&details.things[index])
    }

    func add(_ data: Data, to id: Thing.ID, shot: Shot, from source: DetailPhoto.Source) async {
        guard let thing = thing(id) else { return }
        let name = "\(thing.folder)/\(RoomDetails.folder(named: shot.name))-\(UUID().uuidString.prefix(6).lowercased()).jpg"
        do {
            let size = try await PhotoFile.save(data, to: folder.appending(path: name))
            let photo = DetailPhoto(
                file: name, shot: shot.name, width: Int(size.width), height: Int(size.height), source: source
            )
            change(id) { $0.photos.append(photo) }
        } catch {
            Logger.scanner.error("Detail photo not saved: \(error)")
            problem = "That photo didn’t save: \(error.localizedDescription)"
        }
    }

    func delete(_ photo: DetailPhoto, from id: Thing.ID) {
        do {
            try FileManager.default.removeItem(at: url(of: photo))
            change(id) { $0.photos.removeAll { $0.id == photo.id } }
        } catch {
            problem = "That photo wasn’t deleted: \(error.localizedDescription)"
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try ScanJSON.encode(details, formatting: [.prettyPrinted, .sortedKeys]).write(to: file, options: .atomic)
        } catch {
            Logger.scanner.error("Details not saved: \(error)")
            problem = "Your last change didn’t save: \(error.localizedDescription)"
        }
    }
}
