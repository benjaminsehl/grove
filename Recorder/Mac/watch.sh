#!/bin/bash
# Tells Home Assistant when go2rtc or the Spotter is down or keeps crashing, and when a camera isn't recorded. launchd runs
# this every five minutes. It starts both of them again by itself, so nobody would notice.
set -euo pipefail
cd "$(dirname "$0")"
most=2 # starts since the last look. An update takes one
house=$(sed -n 's/^ *home_assistant: *\([^ ]*\).*/\1/p' go2rtc.yaml)
[ -n "$house" ] || exit 0
token=$(security find-generic-password -s home-assistant-token -w)

ask() { # <curl options>
	printf 'header = "Authorization: Bearer %s"\n' "$token" | # not an argument, which other programs could read
		curl -sSf -m 10 -K - "$@"
}

post() { # <path> <json>
	ask -o /dev/null -H 'Content-Type: application/json' -d "$2" "$house/api/$1"
}

tell() { # <name> [what is wrong]
	local state=off
	[ -z "${2:-}" ] || state=on
	# Home Assistant forgets this when it restarts, so it hears it every time.
	post "states/binary_sensor.grove_video_$1" "{\"state\": \"$state\", \"attributes\": {
		\"device_class\": \"problem\", \"friendly_name\": \"Grove video: $1\", \"problem\": \"${2:-}\"}}" || return 0
	[ "${2:-}" != "$(cat "$1.broken" 2>/dev/null)" ] || return 0
	echo "$(date '+%F %T') $1: ${2:-good again}"
	if [ $state = on ]; then
		post services/persistent_notification/create "{\"notification_id\": \"grove_video_$1\",
			\"title\": \"Grove video\", \"message\": \"$2\"}" && echo "$2" > "$1.broken"
	else
		post services/persistent_notification/dismiss "{\"notification_id\": \"grove_video_$1\"}" && rm "$1.broken"
	fi
}

for name in go2rtc spotter; do
	[ -f "$HOME/Library/LaunchAgents/grove.video.$name.plist" ] || continue
	job=$(launchctl print "gui/$UID/grove.video.$name" 2>/dev/null || true)
	runs=$(sed -n 's/^[[:space:]]*runs = //p' <<< "$job")
	runs=${runs:-0}
	last=$(cat "$name.runs" 2>/dev/null || echo "$runs")
	echo "$runs" > "$name.runs"
	[ "$runs" -ge "$last" ] || last=0 # it was installed anew
	wrong=
	if ! grep -q '^[[:space:]]*state = running' <<< "$job" || [ $((runs - last)) -gt "$most" ]; then
		wrong="$name on the Mac is down or keeps crashing."
	fi
	tell "$name" "$wrong"
done

if missing=$(ask 'http://127.0.0.1:1985/missing?minutes=10'); then
	missing=$(paste -s -d ' ' - <<< "$missing")
	tell cameras "${missing:+Most of the last ten minutes is missing from: $missing}"
fi
