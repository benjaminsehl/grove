import Foundation
import Testing
@testable import Home

struct PresenceTests {
    private let zone = HomeZone(center: Spot(latitude: 45, longitude: -75), radius: 100)

    /// A spot this many metres north of the house.
    private func spot(_ metres: Double, accuracy: Double = 10) -> Spot {
        Spot(latitude: 45 + metres / 111_195, longitude: -75, accuracy: accuracy)
    }

    @Test func `distances are in metres`() {
        #expect(abs(zone.center.distance(to: spot(5_000)) - 5_000) < 5)
    }

    @Test func `the circle around the house is never too small for iOS`() {
        #expect(zone.radius == 150)
        #expect(HomeZone(center: zone.center, radius: 400).radius == 400)
    }

    @Test func `a vague spot doesn't say whether the phone is home`() {
        #expect(zone.contains(spot(50)) == true)
        #expect(zone.contains(spot(400)) == false)
        #expect(zone.contains(spot(400, accuracy: 1_000)) == nil)
        #expect(zone.contains(spot(50, accuracy: 1_000)) == nil)
    }

    @Test func `the house hears a place only while the phone is out and near`() {
        #expect(Whereabouts(isHome: true, spot: spot(20), zone: zone).spot == nil)
        #expect(Whereabouts(isHome: false, spot: spot(8_000), zone: zone).spot == spot(8_000))
        #expect(Whereabouts(isHome: false, spot: spot(40_000), zone: zone).spot == nil)
    }

    @Test func `only leaving, arriving and real moves are news`() {
        let home = Whereabouts(isHome: true, spot: nil, zone: zone)
        let near = Whereabouts(isHome: false, spot: spot(8_000), zone: zone)
        let far = Whereabouts(isHome: false, spot: nil, zone: zone)
        #expect(home.isNews(after: nil))
        #expect(!home.isNews(after: home))
        #expect(near.isNews(after: home) && home.isNews(after: near) && near.isNews(after: far))
        #expect(!far.isNews(after: far))
        #expect(!Whereabouts(isHome: false, spot: spot(7_000), zone: zone).isNews(after: near))
        #expect(Whereabouts(isHome: false, spot: spot(6_000), zone: zone).isNews(after: near))
    }

    @Test func `the message says which zones the phone is in`() {
        let home = Whereabouts(isHome: true, spot: nil, zone: zone).message
        #expect(home == ["type": "update_location", "data": .object(["in_zones": .strings(["zone.home"])])])
        let out = Whereabouts(isHome: false, spot: Spot(latitude: 45.1, longitude: -75, accuracy: 20), zone: zone).message
        #expect(out["data"] == .object([
            "in_zones": .array([]), "gps": .array([.number(45.1), .number(-75)]), "gps_accuracy": .number(20),
        ]))
    }

    /// A phone that the house goes by, and that told it something at `start`.
    private func record(told: Whereabouts) -> PhoneRecord {
        PhoneRecord(
            personID: "sam", personName: "Sam", entityID: "device_tracker.grove", webhook: "hook", zone: zone, earlierTrackers: [],
            isInUse: true, told: told, toldAt: start
        )
    }

    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var home: Whereabouts { Whereabouts(isHome: true, spot: nil, zone: zone) }
    private var out: Whereabouts { Whereabouts(isHome: false, spot: nil, zone: zone) }

    @Test func `the house hears the same again after an hour, but only if the phone looked`() {
        var phone = record(told: out)
        let early = phone.note(out, isSure: true, at: start + 3_599)
        #expect(!early)
        let vague = phone.note(out, isSure: false, at: start + 3_600)
        #expect(!vague)
        let hourly = phone.note(out, isSure: true, at: start + 3_600)
        #expect(hourly)
        #expect(phone.isRepeat)
        phone.heard(out, at: start + 3_600)
        #expect(phone.untold == nil)
        let soonAfter = phone.note(out, isSure: true, at: start + 3_700)
        #expect(!soonAfter)
    }

    @Test func `news that the house missed is told whenever the phone looks again`() {
        var phone = record(told: out)
        let arrived = phone.note(home, isSure: true, at: start + 60)
        #expect(arrived)
        #expect(!phone.isRepeat)
        let vague = phone.note(home, isSure: false, at: start + 61)
        #expect(!vague)
        let again = phone.note(home, isSure: true, at: start + 62)
        #expect(again)
        #expect(phone.untold == home)
    }

    @Test func `an arrival that the house missed isn't told after the phone left again`() {
        var phone = record(told: out)
        let arrived = phone.note(home, isSure: true, at: start + 60)
        #expect(arrived)
        let left = phone.note(out, isSure: true, at: start + 600)
        #expect(left)
        #expect(phone.untold == out)
    }

    @Test func `newer news stays when the house hears an older one`() {
        var phone = record(told: home)
        let left = phone.note(out, isSure: true, at: start + 60)
        #expect(left)
        let returned = phone.note(home, isSure: true, at: start + 120)
        #expect(returned)
        phone.heard(out, at: start + 121)
        #expect(phone.untold == home)
    }

    @Test func `a phone set up before still counts`() throws {
        var old = record(told: out)
        old.toldAt = nil
        let saved = try JSONDecoder().decode(PhoneRecord.self, from: JSONEncoder().encode(old))
        #expect(saved == old)
        var phone = saved
        let first = phone.note(out, isSure: true, at: start)
        #expect(first)
    }

    @Test func `a phone's message goes to both addresses`() throws {
        let server = try #require(Server(address: "http://192.168.1.2:8123", awayAddress: "http://house.ts.net:8123", token: "t"))
        let doors = PhoneTracker(server: server).doors(for: "hook")
        #expect(doors.map(\.absoluteString) == ["http://192.168.1.2:8123/api/webhook/hook", "http://house.ts.net:8123/api/webhook/hook"])
    }
}
