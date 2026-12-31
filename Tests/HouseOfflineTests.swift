import Testing
@testable import Home

struct HouseOfflineTests {
    @Test func `lights, heating and speakers that don't answer are listed with where to look`() {
        #expect(House.demo.offlineDevices == [
            OfflineDevice(id: "bedroom.right", name: "Right Lamp", place: "Bedroom"),
            OfflineDevice(id: "guest.heat", name: "Guest Room", place: "Baseboard"),
            OfflineDevice(id: "office.speaker", name: "Office", place: "Speaker"),
        ])
    }

    @Test func `a lock that doesn't answer comes first`() {
        let house = House.demo.setting(["hall.door": .door(.unreachable)])
        #expect(house.offlineDevices.first == OfflineDevice(id: "hall.door", name: "Front Door", place: "Lock"))
    }

    @Test func `devices that are only off are not offline`() {
        let ids = House.demo.offlineDevices.map(\.id)
        #expect(!ids.contains("bedroom.ceiling"))
        #expect(!ids.contains("bathroom.floor"))
        #expect(!ids.contains("living.tv"))
    }

    @Test func `a device leaves the list once it answers`() {
        let house = House.demo.setting(["bedroom.right": .light(.off)])
        #expect(house.offlineDevices.map(\.id) == ["guest.heat", "office.speaker"])
    }
}
