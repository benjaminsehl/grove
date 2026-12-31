import Foundation
import Testing
@testable import Home

struct EntityUpdateTests {
    @Test func `updates add, change and remove entities`() throws {
        var states: [String: EntityState] = [:]
        try apply(#"{"a": {"light.a": {"s": "on", "a": {"brightness": 128, "effect": "x"}, "lc": 1.5}, "light.b": {"s": "off", "a": {}}}}"#, to: &states)
        #expect(states["light.a"] == EntityState(state: "on", attributes: ["brightness": .number(128), "effect": "x"], lastChanged: Date(timeIntervalSince1970: 1.5), lastUpdated: Date(timeIntervalSince1970: 1.5)))

        try apply(#"{"c": {"light.a": {"+": {"s": "off", "a": {"brightness": null}, "lc": 2.5}, "-": {"a": ["effect"]}}}}"#, to: &states)
        #expect(states["light.a"] == EntityState(state: "off", attributes: ["brightness": .null], lastChanged: Date(timeIntervalSince1970: 2.5), lastUpdated: Date(timeIntervalSince1970: 2.5)))

        try apply(#"{"c": {"light.a": {"+": {"a": {"brightness": 5}, "lu": 3.5}}}}"#, to: &states)
        #expect(states["light.a"]?.lastChanged == Date(timeIntervalSince1970: 2.5))
        #expect(states["light.a"]?.lastUpdated == Date(timeIntervalSince1970: 3.5))

        try apply(#"{"r": ["light.b"]}"#, to: &states)
        #expect(states.keys.sorted() == ["light.a"])
    }

    private func apply(_ json: String, to states: inout [String: EntityState]) throws {
        try JSONDecoder().decode(EntityUpdate.self, from: Data(json.utf8)).apply(to: &states)
    }
}
