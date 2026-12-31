/// How a `PlanAutomation` tells whether anyone is in: from phones or Apple Home, and from room sensors if the plan
/// counts them. README.md tells how the house knows about someone without a phone.
struct PlanPresence {
    /// A switch in Home Assistant that is on while nobody is in, whoever keeps it: an automation or
    /// Apple Home. A house without it goes by the phones alone.
    static let everyoneOutSwitch = "input_boolean.everyone_out"
    /// Why the switch is as it is. "waiting" is not sure yet, "seen" is someone without a phone, such as a guest.
    private static let whoIsIn = "input_select.who_is_in"

    /// Whether the house has that switch.
    let hasSwitch: Bool

    private var source: String { hasSwitch ? Self.everyoneOutSwitch : "zone.home" }
    /// The state of the source while everyone is out.
    private var out: String { hasSwitch ? "on" : "0" }

    /// How long a house stays occupied after a sensor last saw someone.
    private static let quiet = 120
    /// A phone counts as on the way when it came at least this much closer, and is within reach. In kilometres.
    private static let closer = 1, reach = 30

    /// Whether the phones or Apple Home say that everyone is out.
    var isOut: String { "states('\(source)') == '\(out)'" }

    /// How long after Leave Home someone may still be in before it was a false start.
    private static let farewell = "00:30:00"
    /// The house needs an hour after the last one left to be sure that nobody is in.
    private static let doubt = "01:00:00"

    /// Running Leave Home turns the heating down at once, before any phone has left.
    static func leaving(_ script: String) -> JSONValue {
        .object([
            "trigger": "event", "event_type": "script_started", "event_data": .object(["entity_id": .string(script)]), "id": "leaving",
        ])
    }

    /// Leave Home is mostly run at the door. Someone who is still in later gets the usual temperature back.
    var stayed: [JSONValue] {
        let pause: [JSONValue] = hasSwitch ? [
            wait(for: "\(isOut) or is_state('\(Self.whoIsIn)', 'seen')", atMost: Self.farewell),
            wait(for: "not is_state('\(Self.whoIsIn)', 'waiting')", atMost: Self.doubt),
        ] : [.object(["delay": .string(Self.farewell)])]
        return pause + [.object(["condition": "template", "value_template": .string(isSomeoneIn)])]
    }

    private func wait(for condition: String, atMost time: String) -> JSONValue {
        .object(["wait_template": .string("{{ \(condition) }}"), "timeout": .string(time), "continue_on_timeout": .bool(true)])
    }

    func triggers(for away: HeatingPlan.Away, people: [String], sensors: [String]) -> [JSONValue] {
        var triggers: [JSONValue] = [
            .object(["trigger": "state", "entity_id": .string(source), "to": .string(out), "for": "00:10:00", "id": "left"]),
            .object(["trigger": "state", "entity_id": .string(source), "to": .string(out), "for": "24:00:00", "id": "left"]),
            .object(["trigger": "state", "entity_id": .string(source), "from": .string(out), "id": "back"]),
        ]
        if hasSwitch, !people.isEmpty {
            triggers.append(.object(["trigger": "state", "entity_id": .strings(people), "to": "home", "id": "arrived"]))
        }
        if away.countsSensors, !sensors.isEmpty {
            triggers += [
                .object([
                    "trigger": "state", "entity_id": .strings(sensors), "to": "off",
                    "for": .object(["minutes": .number(Double(Self.quiet))]), "id": "left",
                ]),
                .object(["trigger": "state", "entity_id": .strings(sensors), "from": "off", "to": "on", "id": "seen"]),
            ]
        }
        if away.startsOnTheWay, !people.isEmpty {
            // Without "to", it also fires when only the place changes.
            triggers.append(.object(["trigger": "state", "entity_id": .strings(people), "id": "coming"]))
        }
        return triggers
    }

    /// Whether a trigger changes anything. Sensors and phones report all day, and must not undo a change made by hand.
    /// Neither must a heater that drops out for a moment: a change it missed is still being asked for.
    var isNews: String {
        """
        {% set reason = trigger.id | default('asked') %}\(counting(except: "trigger.entity_id if reason == 'seen' else none"))\
        {% if reason == 'left' %}{{ home == 0 and not seen.any }}\
        {% elif reason == 'seen' %}{{ home == 0 and now() > gone and not seen.any \
        and not (trigger.from_state.last_changed > gone and now() - trigger.from_state.last_changed < timedelta(minutes=\(Self.quiet - 1))) }}\
        {% elif reason == 'coming' %}\
        {% set before = distance(trigger.from_state) if trigger.from_state else none %}\
        {% set after = distance(trigger.to_state) if trigger.to_state else none %}\
        {{ home == 0 and not seen.any and before is number and after is number and after < \(Self.reach) and before - after >= \(Self.closer) }}\
        {% elif reason == 'reachable' %}{{ this.attributes.current | default(0) == 0 \
        and now() - trigger.from_state.last_changed > timedelta(hours=1) }}\
        {% elif reason == 'arrived' %}{{ \(isOut) }}\
        {% else %}true{% endif %}
        """
    }

    var isSomeoneIn: String { counting() + "{{ home > 0 or seen.any }}" }

    /// What being out calls for, or none while someone is in or on the way.
    var outTarget: String { "{% if reason == 'coming' %}{{ none }}{% elif reason == 'leaving' %}{{ plan.away.target }}{% else %}" + emptyTarget + "{% endif %}" }

    var emptyTarget: String {
        counting() + """
        {% if not plan.away.isOn or home > 0 or seen.any or not \(isKnown) %}{{ none }}\
        {% elif states.\(source) is defined and now() - states.\(source).last_changed >= timedelta(hours=24) %}{{ plan.away.longTarget }}\
        {% else %}{{ plan.away.target }}{% endif %}
        """
    }

    private var isKnown: String { hasSwitch ? "true" : "states.person | list | count > 0" }

    /// Counts who is home. Someone whose phone isn't reporting counts, so a silent phone can't turn the heat down.
    /// With the switch, only phones that came home well after it went on count, in case Apple Home misses an arrival.
    /// Right after a restart everything seems to have just changed.
    private var home: String {
        hasSwitch ? """
        {% set home = 1 if not \(isOut) else states.person | selectattr('state', 'eq', 'home') \
        | selectattr('last_changed', 'gt', states.\(source).last_changed + timedelta(minutes=5)) | list | count %}
        """ : """
        {% set home = states.person | selectattr('state', 'in', ['home', 'unknown', 'unavailable']) | list | count %}
        """
    }

    /// Counts who is home, and looks for a sensor that sees someone or did so lately. What a sensor saw while the
    /// last person was leaving doesn't count.
    private func counting(except sensor: String = "none") -> String {
        """
        \(home)\
        {% set gone = (states.\(source).last_changed if states.\(source) is defined else now()) + timedelta(minutes=10) %}\
        {% set skipped = \(sensor) %}{% set seen = namespace(any=false) %}\
        {% if plan.away.countsSensors %}{% for sensor in expand(sensors) if sensor.entity_id != skipped %}\
        {% if sensor.state == 'on' or (sensor.state == 'off' and sensor.last_changed > gone \
        and now() - sensor.last_changed < timedelta(minutes=\(Self.quiet - 1))) %}{% set seen.any = true %}{% endif %}\
        {% endfor %}{% endif %}
        """
    }
}
