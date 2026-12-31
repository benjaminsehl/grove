import Foundation

/// The Home Assistant automation that follows a `HeatingPlan`. The plan is stored inside it, under `variables`, and
/// the rest is the same for every heater.
struct PlanAutomation {
    /// Starts the id of every automation this app writes.
    private static let mark = "grove_heating_"
    /// How often it asks again, a minute apart, when the heater doesn't take the new temperature or can't be reached.
    private static let attempts = 480

    let climate: Climate.ID
    let name: String
    let plan: HeatingPlan
    /// The forecast to read, if the house has one.
    var weather: String?
    /// The people whose phones are followed.
    var people: [String] = []
    /// The sensors that see whether someone is in a room.
    var sensors: [String] = []
    /// Whether Apple Home tells this house when everyone is out.
    var hasEveryoneOutSwitch = false
    /// The script that is run when everyone leaves, if the house has one.
    var leaveScript: String?

    private var warmUp: PlanWarmUp? { plan.warmUp.map { _ in PlanWarmUp(climate: climate) } }
    private var easing: PlanEasing? { plan.warmUp.map { _ in PlanEasing(climate: climate) } }
    private var presence: PlanPresence { PlanPresence(hasSwitch: hasEveryoneOutSwitch) }

    /// Its id in Home Assistant's list of automations, which isn't its entity id.
    var id: String { Self.id(for: climate) }

    static func id(for climate: Climate.ID) -> String {
        mark + (climate.split(separator: ".").last ?? "")
    }

    /// Reads the plan back out of an automation.
    static func plan(in config: [String: JSONValue]) -> HeatingPlan? {
        guard case .object(let variables) = config["variables"], let plan = variables["plan"],
              let data = try? JSONEncoder().encode(plan)
        else { return nil }
        return try? JSONDecoder().decode(HeatingPlan.self, from: data)
    }

    func config() throws -> [String: JSONValue] {
        let plan = try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(plan))
        return [
            "id": .string(id),
            "alias": .string("Heating plan \(name)"),
            "description": "Written by Grove. Change it in the app, because the app replaces the whole automation.",
            "mode": "restart",
            "variables": .object(["plan": plan, "sensors": .strings(sensors)]),
            "triggers": .array(triggers),
            "conditions": .array([Self.check(presence.isNews)] + (warmUp.map { [Self.check($0.isTime)] } ?? [])),
            "actions": .array(actions),
        ]
    }

    private var triggers: [JSONValue] {
        var triggers: [JSONValue] = [
            .object(["trigger": "homeassistant", "event": "start", "id": "start"]),
            .object([
                "trigger": "state", "entity_id": .string(climate), "from": .strings(["unavailable", "unknown"]),
                "not_to": .strings(["unavailable", "unknown"]), "for": "00:00:30", "id": "reachable",
            ]),
            at((plan.days.flatMap(\.changes) + plan.oneOffs.flatMap(\.changes)).map(\.minute), id: "time"),
        ]
        if warmUp != nil { triggers.append(PlanWarmUp.trigger) }
        if plan.away.isOn { triggers += presence.triggers(for: plan.away, people: people, sensors: sensors) }
        if plan.away.isOn, let leaveScript { triggers.append(PlanPresence.leaving(leaveScript)) }
        return triggers
    }

    private func at(_ minutes: [Int], id: String) -> JSONValue {
        let times = Set(minutes).sorted().map { minute in
            let (hour, rest) = minute.quotientAndRemainder(dividingBy: 60)
            return [hour, rest, 0].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
        }
        return .object(["trigger": "time", "at": .strings(times), "id": .string(id)])
    }

    private var actions: [JSONValue] {
        // Phones and heaters need a moment to report after a restart.
        let pause: JSONValue = .object([
            "if": .array([.object(["condition": "trigger", "id": "start"])]),
            "then": .array([.object(["delay": "00:01:00"])]),
        ])
        var actions: [JSONValue] = [pause] + forecast + choosing
        actions += temperatures(out: presence.outTarget) + asking
        if plan.away.isOn, plan.away.startsOnTheWay { actions.append(givingUp) }
        if plan.away.isOn, leaveScript != nil { actions.append(stayingAfterAll) }
        if let easing { actions.append(easing.finishing(asking: asking)) }
        return actions
    }

    /// Ends Leave Home for someone who didn't go, unless they set the heater themselves.
    private var stayingAfterAll: JSONValue {
        .object([
            "if": .array([Self.check("{{ reason == 'leaving' }}")]),
            "then": .array(presence.stayed + [Self.check(comparison + "{{ not hand.found }}")] + temperatures(out: "{{ none }}") + asking),
        ])
    }

    /// Someone who seemed to be on the way may have turned off, and then the house is still empty.
    private var givingUp: JSONValue {
        .object([
            "if": .array([Self.check("{{ reason == 'coming' }}")]),
            "then": .array([
                .object(["wait_template": .string(presence.isSomeoneIn), "timeout": "01:00:00", "continue_on_timeout": .bool(true)]),
                Self.check("{{ not wait.completed }}"),
            ] + temperatures(out: presence.emptyTarget) + asking),
        ])
    }

    /// Works out the temperatures from the plan. Each step uses only what earlier steps found, because the order
    /// within a step isn't kept.
    private var choosing: [JSONValue] {
        [
            Self.variables([
                "today": "{{ (daily[weather].forecast | first) if daily is defined and weather in daily and daily[weather].forecast else {} }}",
                "outside": "{{ state_attr(weather, 'temperature') }}",
                "reason": "{{ trigger.id | default('asked') }}",
            ]),
            Self.variables([
                "high": "{{ [today.temperature, outside] | select('number') | max | default(none) }}",
                "low": "{{ [today.templow, outside] | select('number') | min | default(none) }}",
            ]),
            Self.variables([
                "kind": .string(Self.kind),
                "week": "{{ 'weekends' if now().weekday() >= 5 else 'weekdays' }}",
            ]),
            Self.variables([
                "changes": "{% set special = plan.oneOffs | default([]) | selectattr('date', 'eq', now().date() | string) | list %}{% for date in special %}{{ date.changes }}{% endfor %}{% if not special %}{% for day in plan.days if day.week in ['all', week] and day.weather | default(kind, true) == kind %}{% if loop.first %}{{ day.changes }}{% endif %}{% endfor %}{% endif %}",
                "clock": "{% set time = trigger.now | default(now()) %}{{ time.hour * 60 + time.minute }}",
            ]),
            Self.variables(["ahead": .string(warmUp?.ahead ?? "{{ 0 }}")]),
            // While the house warms up for a time, that time's temperature counts already.
            Self.variables(["minute": "{{ clock + ahead }}"]),
            // Times for another kind of day don't count, so a setting made by hand stays. In an empty house they do,
            // because every trigger ends the wait for someone on the way.
            Self.check("{{ reason not in ['time', 'warm'] or (reason == 'warm' and ahead > 0) or (reason == 'time' and clock in changes | map(attribute='minute')) or (reason == 'time' and plan.away.isOn and plan.away.startsOnTheWay and \(presence.isOut)) }}"),
        ]
    }

    /// Works out the temperatures to ask for, given what being out calls for.
    private func temperatures(out: String) -> [JSONValue] {
        [
            Self.variables([
                "now_target": "{{ (changes | selectattr('minute', 'le', minute) | list | last | default(changes | last)).target }}",
                "out_target": .string(out),
            ]),
            Self.variables(["easing": .string(easing?.easing ?? "{{ 0 }}")]),
            Self.variables([
                // Off stays off, and being out never asks for more than the time of day does.
                "warm": "{{ none if now_target.warmTo is not defined or (out_target is mapping and out_target.warmTo is not defined) else [now_target.warmTo - easing, out_target.warmTo | default(99)] | min }}",
                "cool": "{{ none if now_target.coolTo is not defined else [now_target.coolTo, out_target.coolTo | default(-99)] | max }}",
            ]),
            Self.variables([
                "mode": "{{ 'off' if warm is none else 'heat' if cool is none else 'heat_cool' }}",
            ]),
        ]
    }

    private static func variables(_ values: [String: JSONValue]) -> JSONValue {
        .object(["variables": .object(values)])
    }

    private static func check(_ template: String) -> JSONValue {
        .object(["condition": "template", "value_template": .string(template)])
    }

    /// Reads the forecast if the plan depends on it. Without internet since a restart, Home Assistant doesn't even know
    /// the action, and asking anyway would end the plan.
    private var forecast: [JSONValue] {
        guard let weather, plan.dependsOnWeather else { return [Self.variables(["weather": "weather.none"])] }
        return [Self.variables(["weather": .string(weather), "daily": .object([:])]), .object([
            "if": .array([Self.check("{{ states('\(weather)') not in ['unavailable', 'unknown'] }}")]),
            "then": .array([.object([
                "action": "weather.get_forecasts", "target": .object(["entity_id": .string(weather)]),
                "data": .object(["type": "daily"]), "response_variable": "daily", "continue_on_error": .bool(true),
            ])]),
        ])]
    }

    /// Asks for the temperature until the heater says that it has it, or until someone sets it to something else.
    private var asking: [JSONValue] {
        let reading = Self.variables(["before": .string(reading)])
        return [reading, .object(["repeat": .object([
            "sequence": .array([.object([
                // A heater that couldn't be reached at first is read when it is back.
                "if": .array([Self.check("{{ before.mode in ['unavailable', 'unknown'] }}")]), "then": .array([reading]),
            ])] + attempt),
            "until": .array([Self.check("{% if wait.completed or repeat.index >= \(Self.attempts) %}true{% else %}\(isSetByHand){% endif %}")]),
        ])])]
    }

    private static let temperatureAttributes = ["temperature", "target_temp_low", "target_temp_high"]

    /// How the heater is set now.
    private var reading: String {
        let values = Self.temperatureAttributes.map { "'\($0)': state_attr('\(climate)', '\($0)')" }
        return "{{ {'mode': states('\(climate)'), \(values.joined(separator: ", "))} }}"
    }

    /// Whether any part of the setting is neither what it was nor what was asked for. A heater that has taken only
    /// some of what was asked for passes.
    private var isSetByHand: String { comparison + "{{ hand.found }}" }

    /// Finds out whether the heater was set by hand, as `hand.found`.
    private var comparison: String {
        """
        {% set after = states('\(climate)') %}{% set hand = namespace(found=false) %}\
        {% if after not in ['unavailable', 'unknown'] and before.mode not in ['unavailable', 'unknown'] %}\
        {% set hand.found = after not in [before.mode, mode] %}\
        {% for name, wanted in [('temperature', warm), ('target_temp_low', warm), ('target_temp_high', cool)] %}\
        {% set value = state_attr('\(climate)', name) %}\
        {% if value is number and before[name] is number and (value - before[name]) | abs >= 0.3 \
        and not (wanted is number and (value - wanted) | abs < 0.3) %}{% set hand.found = true %}{% endif %}\
        {% endfor %}{% endif %}
        """
    }

    private var attempt: [JSONValue] {
        let target: JSONValue = .object(["entity_id": .string(climate)])
        func ask(_ mode: String, _ data: [String: JSONValue]) -> JSONValue {
            .object(["if": .array([Self.check("{{ mode == '\(mode)' }}")]), "then": .array([.object([
                "action": "climate.set_temperature", "target": target, "data": .object(data), "continue_on_error": .bool(true),
            ])])])
        }
        return [
            .object([
                "action": "climate.set_hvac_mode", "target": target, "data": .object(["hvac_mode": "{{ mode }}"]),
                "continue_on_error": .bool(true),
            ]),
            ask("heat", ["temperature": "{{ warm }}"]),
            ask("heat_cool", ["target_temp_low": "{{ warm }}", "target_temp_high": "{{ cool }}"]),
            .object(["wait_template": .string(taken), "timeout": "00:01:00", "continue_on_timeout": .bool(true)]),
        ]
    }

    /// Whether the heater reports what it was asked for. Heaters may round.
    private var taken: String {
        func agrees(_ attribute: String, _ wanted: String) -> String {
            "(state_attr('\(climate)', '\(attribute)') | float(-99) - \(wanted)) | abs < 0.3"
        }
        return """
        {{ is_state('\(climate)', mode) and (mode == 'off' or (mode == 'heat' and \(agrees("temperature", "warm"))) \
        or (mode == 'heat_cool' and \(agrees("target_temp_low", "warm")) and \(agrees("target_temp_high", "cool")))) }}
        """
    }

    /// Without any forecast, winter months count as cold.
    private static let kind = """
    {% if high is not number %}{{ 'cold' if now().month in [11, 12, 1, 2, 3, 4] else 'mild' }}\
    {% elif high >= \(DayWeather.hotHigh) %}hot\
    {% elif high < \(DayWeather.coldHigh) or low < \(DayWeather.coldLow) %}cold\
    {% else %}mild{% endif %}
    """
}
