/// How a `PlanAutomation` starts the heat early enough to be warm on time. It goes by what the heater measures, so it
/// needs no forecast. When that is unknown or old, the heat starts at the time itself, like in any schedule.
struct PlanWarmUp {
    let climate: Climate.ID

    static let trigger: JSONValue = .object(["trigger": "time_pattern", "minutes": "/5", "id": "warm"])
    /// Hours without news after which a temperature doesn't count.
    private static let patience = 3

    /// How many minutes ahead the plan is, from `changes`: until the next time if the heat has to run for it now, or 0.
    var ahead: String { "\(macro){{ lead(changes) | int }}" }

    /// Looks every few minutes, and is only true when the heat has to start. A heater that isn't at the plan's own
    /// temperature was set by hand or turned down for an empty house, or is warming up already, and is left alone.
    var isTime: String {
        """
        \(macro){% if trigger.id | default('asked') != 'warm' %}true{% else %}\
        {% set changes = namespace(lists=[]) %}{% set today = now().date() | string %}\
        {% for day in plan.oneOffs | default([]) if day.date == today %}{% set changes.lists = changes.lists + [day.changes] %}{% endfor %}\
        {% if not changes.lists %}{% set week = 'weekends' if now().weekday() >= 5 else 'weekdays' %}\
        {% for day in plan.days if day.week in ['all', week] %}{% set changes.lists = changes.lists + [day.changes] %}{% endfor %}{% endif %}\
        {% set asked = state_attr('\(climate)', 'target_temp_low') or state_attr('\(climate)', 'temperature') %}\
        {% set due = namespace(any=false) %}\
        {% for list in changes.lists if asked is number %}\
        {% set usual = (list | selectattr('minute', 'le', now().hour * 60 + now().minute) | list | last | default(list | last)).target.warmTo | default(none) %}\
        {% if usual is number and (asked - \(PlanEasing.told)) | abs < 0.3 and lead(list) | int > 0 %}{% set due.any = true %}{% endif %}\
        {% endfor %}{{ due.any }}{% endif %}
        """
    }

    /// The same sum as `WarmUp.minutes(from:to:)`. Only the next time counts, and only if it is later today.
    private var macro: String {
        """
        {% macro lead(changes) %}\
        {% set clock = now().hour * 60 + now().minute %}\
        {% set warmth = state_attr('\(climate)', 'current_temperature') %}\
        {% set before = (changes | selectattr('minute', 'le', clock) | list | last | default(changes | last)).target.warmTo | default(none) %}\
        {% set next = changes | selectattr('minute', 'gt', clock) | list | first | default(none) %}\
        {% set wanted = next.target.warmTo | default(none) if next else none %}\
        {% if warmth is number and before is number and wanted is number and wanted > before \
        and now() - states.\(climate).last_reported < timedelta(hours=\(Self.patience)) %}\
        {% set rise = wanted - \(WarmUp.nearEnough) - warmth %}\
        {% set needed = [plan.warmUp.delay + plan.warmUp.perDegree * rise, \(WarmUp.longest)] | min if rise > 0 else 0 %}\
        {{ next.minute - clock if next.minute - clock <= needed else 0 }}\
        {% else %}0{% endif %}{% endmacro %}
        """
    }
}
