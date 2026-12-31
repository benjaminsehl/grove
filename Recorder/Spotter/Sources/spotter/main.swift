import AVFoundation
import SpotterKit

// spotter http://recorder:1985        watches all cameras of the recorder
// spotter look <pictures or videos>   shows what it finds in files, and how long that takes
// spotter signs <videos>              shows what they tell about sleep, only as numbers
// spotter naps <camera>               shows the naps in what it noted, with the rules as they are now

setlinebuf(stdout)
let words = CommandLine.arguments.dropFirst()

if words.first == "look" {
    let eye = Eye()
    print(try eye.devices().joined(separator: ", "))
    for path in words.dropFirst() {
        let file = URL(filePath: path)
        let clock = ContinuousClock()
        func show(_ time: Int64, _ find: () throws -> [Sighting]) rethrows {
            var found: [Sighting] = []
            let duration = try clock.measure { found = try find() }
            print(file.lastPathComponent, time, duration, found.map { "\($0.kind) \($0.box)" })
        }
        if file.pathExtension == "mp4" {
            try await Film.pictures(of: AVURLAsset(url: file), every: 500) { picture, time in try show(time) { try eye.look(at: picture) } }
        } else {
            try show(0) { try eye.look(at: file) }
        }
    }
    exit(0)
}

let signs = URL.applicationSupportDirectory.appending(path: "Grove Video/naps", directoryHint: .isDirectory)

if words.first == "signs" {
    print("unknown voices:", try Ear.unknownVoices())
    for path in words.dropFirst() {
        let clock = ContinuousClock(), start = clock.now
        var reader = SignReader(start: 0, end: 0)
        let eye = Eye(), video = AVURLAsset(url: URL(filePath: path))
        try await Film.pictures(of: video, every: 500) { picture, time in
            reader.look(at: picture, with: try eye.look(at: picture), step: 500)
            reader.signs.end = time + 500
        }
        try await reader.listen(to: video)
        let found = reader.signs
        print(String(decoding: try JSONEncoder().encode(found), as: UTF8.self), clock.now - start)
    }
    exit(0)
}

if words.first == "naps" {
    guard let camera = words.dropFirst().first else {
        print("usage: spotter naps <camera>")
        exit(1)
    }
    func clock(_ time: Int64) -> String {
        Date(timeIntervalSince1970: Double(time) / 1000).formatted(.dateTime.month().day().hour().minute())
    }
    for nap in NapReader().naps(in: try SignBook(camera: camera, in: signs).signs(since: 0)) {
        print("down \(clock(nap.down)), asleep \(clock(nap.asleep)), woke \(nap.woke.map(clock) ?? "-") (\(nap.ending?.rawValue ?? "asleep")), slept \(nap.slept / 60_000) min")
    }
    exit(0)
}

guard let server = words.first.flatMap(URL.init(string:)), server.host() != nil, let token = homeAssistantToken() else {
    print("usage: spotter <address of the recorder>, with the Home Assistant token in the Keychain")
    exit(1)
}
let recorder = RecorderClient(server: server, token: token)
var watchers: [String: Task<Void, Never>] = [:]
while true {
    do {
        let cameras = try await recorder.cameras()
        for (camera, watcher) in watchers where !cameras.contains(where: { $0.name == camera }) {
            watcher.cancel()
            watchers[camera] = nil
        }
        let now = Int64(Date.now.timeIntervalSince1970 * 1000)
        for camera in cameras where watchers[camera.name] == nil {
            var naps: NapWatch?
            do {
                if camera.child != nil { naps = try NapWatch(book: SignBook(camera: camera.name, in: signs), now: now) }
            } catch {
                print("\(camera.name): watching without naps: \(error)")
            }
            let watcher = Watcher(camera: camera, recorder: recorder)
            watchers[camera.name] = Task.detached { await watcher.run(from: now, naps: naps) }
        }
    } catch {
        print("no answer from the recorder: \(error)")
    }
    try? await Task.sleep(for: .seconds(30))
}
