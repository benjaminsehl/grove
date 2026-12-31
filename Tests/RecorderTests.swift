import Foundation
import Testing
@testable import Home

struct RecorderTests {
    private func camera(_ name: String) -> Camera { Camera(id: "camera.\(name)", name: name, room: nil) }

    @Test func `the recorder's names mean cameras however they are written`() throws {
        let json = Data(#"[{"name":"FRONT_DOOR","start":1000,"end":2000}]"#.utf8)
        let recorded = try #require(JSONDecoder().decode([RecorderAnswer.Recorded].self, from: json).first)
        func match(_ camera: Camera) -> RecorderAnswer.Recorded? {
            RecorderAnswer.Recorded.match(for: camera, in: [recorded], among: [camera])
        }
        #expect(match(camera("Front Door")) == recorded)
        #expect(match(camera("Back Door")) == nil)
        #expect(recorded.recordingMode == nil)
    }

    @Test func `a renamed camera is still found by its room, when it is alone there`() throws {
        let json = Data(#"[{"name":"DEN","start":0,"end":0,"mode":"live"},{"name":"HALL","start":0,"end":0,"mode":"new"}]"#.utf8)
        let recorded = try JSONDecoder().decode([RecorderAnswer.Recorded].self, from: json)
        let renamed = Camera(id: "a", name: "Bookshelf", room: "den"), other = Camera(id: "b", name: "Window", room: "den")
        let hall = Camera(id: "c", name: "Hall", room: "hall")
        #expect(RecorderAnswer.Recorded.match(for: renamed, in: recorded, among: [renamed, hall])?.recordingMode == .live)
        #expect(RecorderAnswer.Recorded.match(for: renamed, in: recorded, among: [renamed, other, hall]) == nil)
        #expect(RecorderAnswer.Recorded.match(for: hall, in: recorded, among: [renamed, hall])?.name == "HALL")
        #expect(recorded[1].recordingMode == nil)
    }

    @Test func `moments become events, and unknown kinds are left out`() throws {
        let json = Data("""
        [{"id":"a","camera":"DEN","kind":"person","start":1000,"end":4000,"path":[[2000,0.1,0.2,0.3,0.4],[1000,1]]},
         {"id":"b","camera":"DEN","kind":"dragon","start":1000,"end":4000}]
        """.utf8)
        let events = try JSONDecoder().decode([RecorderAnswer.Moment].self, from: json).map { $0.event(on: "camera.den") }
        #expect(events[0]?.kind == .person)
        #expect(events[0]?.time == DateInterval(start: Date(timeIntervalSince1970: 1), duration: 3))
        #expect(events[0]?.path == [Sighting(time: Date(timeIntervalSince1970: 2), box: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4))])
        #expect(events[1] == nil)
    }

    @Test func `times go to the recorder in milliseconds, with the token beside them`() {
        let web = RecorderWeb(address: URL(string: "http://mac.example.ts.net:1985")!, token: "secret")
        let url = web.url("DEN/play.m3u8", during: DateInterval(start: Date(timeIntervalSince1970: 10), duration: 5))
        #expect(url.absoluteString == "http://mac.example.ts.net:1985/DEN/play.m3u8?from=10000&to=15000")
        #expect(web.headers == ["Authorization": "Bearer secret"])
    }
}
