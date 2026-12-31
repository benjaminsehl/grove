import Foundation

/// One appliance, and the sensors that say what it is doing and when it will be done.
struct ApplianceBlueprint: Sendable {
    let entityIDs: [String]
    private let kind: Appliance.Kind
    private let stateSensor: String
    private let finishSensor: String?

    /// Every appliance has one sensor for its state: "current status" from LG, "operation state" from Bosch.
    init?(_ entity: Registry.Entity, in registry: Registry) {
        guard entity.domain == "sensor", entity.hidden_by == nil,
              entity.entity_id.hasSuffix("_current_status") || entity.entity_id.hasSuffix("_operation_state"),
              let kind = Appliance.Kind(entityID: entity.entity_id) else { return nil }
        self.kind = kind
        stateSensor = entity.entity_id
        finishSensor = registry.entities.first {
            $0.device_id != nil && $0.device_id == entity.device_id && $0.domain == "sensor"
                && ($0.entity_id.hasSuffix("_remaining_time") || $0.entity_id.hasSuffix("_program_finish_time"))
        }?.entity_id
        entityIDs = [stateSensor] + [finishSensor].compactMap(\.self)
    }

    func appliance(from states: [String: EntityState]) -> Appliance {
        Appliance(
            id: stateSensor,
            kind: kind,
            state: Appliance.State(homeAssistantName: states[stateSensor]?.state ?? "unavailable"),
            finish: finishSensor.flatMap { states[$0] }.flatMap { Date(homeAssistantText: $0.state) }
        )
    }
}

private extension Appliance.Kind {
    init?(entityID: String) {
        let words = entityID.split { $0 == "." || $0 == "_" }
        // The dryer is called "laundry", but a washer can stand in a laundry room, so that word counts last.
        let kinds: [(Substring, Self)] = [
            ("dishwasher", .dishwasher), ("washer", .washer), ("dryer", .dryer), ("laundry", .dryer),
        ]
        guard let kind = kinds.first(where: { words.contains($0.0) })?.1 else { return nil }
        self = kind
    }
}

extension Appliance.State {
    /// LG and Bosch use different words. One that isn't here is shown as it is, because LG has dozens for
    /// the steps of a wash.
    init(homeAssistantName name: String) {
        self = switch name {
        case "unavailable": .unreachable
        case "unknown", "": .unknown
        case "power_off", "inactive": .off
        case "initial", "initializing", "power_on", "standby", "sleep", "ready": .ready
        case "reserved", "delayedstart": .scheduled
        case "pause", "paused", "rinse_hold": .paused
        case "end", "done", "complete", "running_end", "finished": .finished
        case "error", "power_fail", "actionrequired": .needsAttention
        case "run": .busy("Running")
        case "add_drain": .busy("Filling")
        default: .busy(name.prefix(1).uppercased() + name.dropFirst().replacing("_", with: " "))
        }
    }
}
