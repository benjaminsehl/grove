/// How a `PlanAutomation` sets a heater under what the plan wants, so that the house doesn't end up too warm: see `Easing`.
struct PlanEasing {
    let climate: Climate.ID

    /// How long it waits for a house that doesn't get warm.
    private static let patience = "05:00:00"

    /// How far under `now_target` to set the heater. Nobody waits for the last bit while everyone is out or leaving.
    var easing: String {
        """
        {% set wanted = now_target.warmTo | default(none) %}\
        {% set warmth = state_attr('\(climate)', 'current_temperature') %}\
        {% if wanted is not number or out_target is mapping or not changes | map(attribute='target') | selectattr('warmTo', 'defined') \
        | selectattr('warmTo', 'lt', wanted) | list %}{{ 0 }}\
        {% elif reason not in ['coming', 'leaving'] and warmth is number and (warmth <= wanted - \(Easing.cold) \
        or (\(isHeating) and \(isSet("wanted - \(Easing.whenCold)")))) %}{{ \(Easing.whenCold) }}\
        {% else %}{{ \(Easing.usual) }}{% endif %}
        """
    }

    /// Once the house is nearly there and the heat has stopped, sets the heater to what keeps it warm. A heater that
    /// was set by hand in the meantime is left alone.
    func finishing(asking: [JSONValue]) -> JSONValue {
        let asked = "state_attr('\(climate)', 'current_temperature') | float(-99) >= warm and not \(isHeating)"
        let isHandedOver = "states('\(climate)') not in ['unavailable', 'unknown', mode] or (\(told) is number and not \(isSet("warm")))"
        return .object([
            "if": .array([check("{{ easing == \(Easing.whenCold) }}")]),
            "then": .array([
                .object([
                    "wait_template": .string("{{ (\(asked)) or \(isHandedOver) }}"),
                    "timeout": .string(Self.patience), "continue_on_timeout": .bool(true),
                ]),
                .object([
                    "if": .array([check("{{ not (\(isHandedOver)) }}")]),
                    "then": .array([.object(["variables": .object([
                        "warm": .string("{{ warm + \(Easing.whenCold - Easing.usual) }}"),
                    ])])] + asking),
                ]),
            ]),
        ])
    }

    /// What a heater is told for `usual`, the plan's temperature at that time of the day in `list`.
    static let told = """
    (usual - (\(Easing.usual) if list | map(attribute='target') | selectattr('warmTo', 'defined') \
    | selectattr('warmTo', 'lt', usual) | list else 0))
    """

    private var isHeating: String { "is_state_attr('\(climate)', 'hvac_action', 'heating')" }
    private var told: String { "(state_attr('\(climate)', 'target_temp_low') or state_attr('\(climate)', 'temperature'))" }

    private func isSet(_ degrees: String) -> String { "(\(told) | float(-99) - (\(degrees))) | abs < 0.1" }

    private func check(_ template: String) -> JSONValue {
        .object(["condition": "template", "value_template": .string(template)])
    }
}
