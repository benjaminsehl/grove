import Foundation
import Testing
@testable import Home

struct AlarmTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private static let camera = Fixtures.entity("alarm_control_panel.porch_camera_security_system", name: "Security System")

    private static func blueprint(_ states: [String: EntityState]) -> HouseBlueprint {
        HouseBlueprint(
            registry: Registry(
                floors: [], areas: [], devices: [], entities: [camera, Fixtures.entity("alarm_control_panel.alarm", name: "Alarm")]
            ),
            states: states.merging([camera.entity_id: EntityState(state: "armed_home", attributes: [:])]) { $1 }
        )
    }

    @Test(arguments: [
        ("disarmed", Alarm.State.off), ("arming", .leaving), ("armed_away", .on), ("pending", .noticed), ("triggered", .sounding),
        ("unavailable", .unreachable),
    ])
    func `it reads the alarm`(state: String, expected: Alarm.State) {
        let states = [
            "alarm_control_panel.alarm": EntityState(state: state, attributes: [:]),
            "input_text.alarm_room": EntityState(state: "Hall", attributes: [:]),
            "input_boolean.alarm_lights": EntityState(state: "on", attributes: [:]),
            "input_text.last_seen_room": EntityState(state: "Kitchen", attributes: [:]),
            "input_datetime.last_seen_inside": EntityState(state: "", attributes: ["timestamp": .number(1_800_000_000)]),
        ]
        let blueprint = Self.blueprint(states)
        #expect(Set(blueprint.entityIDs) == Set(states.keys))
        #expect(blueprint.house(from: states).alarm == Alarm(
            id: "alarm_control_panel.alarm", state: expected, lights: .init(id: "input_boolean.alarm_lights", isOn: true), room: "Hall", lastSeen: .init(room: "Kitchen", time: Self.now)
        ))
    }

    @Test func `a house without one has none`() {
        #expect(HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states).house(from: Fixtures.states).alarm == nil)
    }

    @Test func `a camera's own alarm is not the house's`() {
        let states = [Self.camera.entity_id: EntityState(state: "armed_home", attributes: [:])]
        let registry = Registry(floors: [], areas: [], devices: [], entities: [Self.camera])
        #expect(HouseBlueprint(registry: registry, states: states).house(from: states).alarm == nil)
    }

    @Test func `turning it on is confirmed once it leaves time to get out`() {
        var house = House.demo
        let target = HouseCommand.arm("alarm").expectedStates
        #expect(house.setting(target).alarm?.state == .leaving)
        #expect(!house.confirms(.alarm(.leaving), for: "alarm"))
        house.alarm?.state = .leaving
        #expect(house.confirms(.alarm(.leaving), for: "alarm"))
        #expect(house.name(of: "alarm") == "Alarm")
    }

    @Test func `only someone seen lately and away from the doors may still be in`() {
        func sight(_ room: String, _ ago: TimeInterval) -> Alarm.Sight? {
            Alarm(id: "alarm", state: .off, lastSeen: .init(room: room, time: Self.now - ago)).maybeStillIn(at: Self.now)
        }
        #expect(sight("Kitchen", 120)?.room == "Kitchen")
        #expect(sight("Kitchen", 3600) == nil)
        #expect(sight("Hall", 120) == nil)
        #expect(Alarm(id: "alarm", state: .off).maybeStillIn(at: Self.now) == nil)
    }

    @Test func `it is beside the scenes while it is on, and just after Leave`() {
        var house = House.demo
        #expect(!house.isAlarmNear(at: Self.now))
        let leave = house.scenes.firstIndex { $0.id == "leave" }!
        house.scenes[leave].lastRun = Self.now - 60
        #expect(house.isAlarmNear(at: Self.now))
        #expect(!house.isAlarmNear(at: Self.now + 600))
        house.alarm?.state = .on
        #expect(house.isAlarmNear(at: Self.now + 600))
        house.alarm = nil
        #expect(!house.isAlarmNear(at: Self.now))
    }

    @Test func `its lights are switched apart from it, and are optional`() {
        let house = House.demo, command = HouseCommand.setAlarmLights("alarm.lights", isOn: true)
        #expect(!house.confirms(.alarmLights(isOn: true), for: "alarm.lights"))
        #expect(house.setting(command.expectedStates).alarm?.lights?.isOn == true)
        #expect(house.setting(command.expectedStates).alarm?.state == .off)
        #expect(command.serviceCall["domain"] == "input_boolean")
        #expect(Self.blueprint(["alarm_control_panel.alarm": EntityState(state: "disarmed", attributes: [:])])
            .house(from: [:]).alarm?.lights == nil)
    }

    @Test func `its code goes along`() {
        let call = HouseCommand.disarm("alarm_control_panel.alarm").serviceCall.adding(code: "2468")
        #expect(call["service"] == "alarm_disarm")
        #expect(call["service_data"] == .object(["code": "2468"]))
        #expect(call["target"] == .object(["entity_id": .strings(["alarm_control_panel.alarm"])]))
    }
}
