import Testing
@testable import Home

struct MatterHouseTests {
    @Test func `a bridge gets the name, not one of the things on it`() {
        let lamp = MatterHouse.Entry(id: "lamp", via_device_id: "bridge")
        let bridge = MatterHouse.Entry(id: "bridge", via_device_id: nil)
        #expect(MatterHouse.main(of: [lamp, bridge])?.id == "bridge")
        #expect(MatterHouse.main(of: [lamp])?.id == "lamp")
        #expect(MatterHouse.main(of: [])?.id == nil)
    }

    @Test func `Matter has to be in Home Assistant before Apple's sheet can add to it`() {
        #expect(DeviceKind(id: "matter", name: "Matter", isUsed: true).isMatter)
        #expect(!DeviceKind(id: "matter", name: "Matter").isMatter)
    }
}
