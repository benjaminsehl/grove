#!/bin/bash
# ./install.sh <go2rtc> [spotter]    installs them for this user, and starts them now and at every login
# ./install.sh spotter <spotter>     updates only the spotter, so nothing is missing from the recordings
# ./install.sh nas <smb address>     connects the NAS folder at login, and again when it is gone
# ./install.sh remove                stops all of it. Settings, secrets and recordings stay
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
folder="$HOME/Library/Application Support/Grove Video"
agents="$HOME/Library/LaunchAgents"
logs="$HOME/Library/Logs/Grove Video"

stop() { # <name>
	launchctl bootout "gui/$UID/grove.video.$1" 2>/dev/null || true
	rm -f "$agents/grove.video.$1.plist"
}

# macOS remembers what a program may do by its signature. Signed by you, an update keeps the permissions.
program() { # <file> <name>
	install -m 755 "$1" "$folder/$2"
	local signer
	signer=$(security find-identity -v -p codesigning | sed -n 's/.*) \([0-9A-F]\{40\}\) "Apple Development.*/\1/p' | head -1)
	[ -z "$signer" ] || codesign --force --sign "$signer" --identifier "grove.video.$2" "$folder/$2"
}

start() { # <name> <program> [argument]
	local plist="$agents/grove.video.$1.plist"
	plutil -create xml1 "$plist"
	plutil -insert Label -string "grove.video.$1" "$plist"
	plutil -insert ProgramArguments -array "$plist"
	for word in "${@:2}"; do plutil -insert ProgramArguments -string "$word" -append "$plist"; done
	plutil -insert RunAtLoad -bool true "$plist"
	case $1 in
	nas) plutil -insert StartInterval -integer 60 "$plist" ;;
	watch) plutil -insert StartInterval -integer 300 "$plist" ;;
	*) plutil -insert KeepAlive -bool true "$plist" ;;
	esac
	plutil -insert ProcessType -string Interactive "$plist" # or macOS slows it down as background work
	plutil -insert StandardOutPath -string "$logs/$1.log" "$plist"
	plutil -insert StandardErrorPath -string "$logs/$1.log" "$plist"
	launchctl bootstrap "gui/$UID" "$plist"
}

startSpotter() { # <program>
	program "$1" spotter
	start spotter "$folder/spotter" http://127.0.0.1:1985
}

startWatch() {
	install -m 755 "$here/watch.sh" "$folder/watch.sh"
	start watch "$folder/watch.sh"
}

go2rtc=${1:?the go2rtc program, or remove}
mkdir -p "$folder" "$agents" "$logs"
if [ "$go2rtc" = nas ]; then
	stop nas
	install -m 755 "$here/nas.sh" "$folder/nas.sh"
	start nas "$folder/nas.sh" "${2:?the address, like smb://media.local/Security}"
	exit
fi
if [ "$go2rtc" = spotter ]; then
	new=${2:?the spotter program}
	stop watch
	stop spotter
	startSpotter "$new"
	startWatch
	exit
fi
stop watch
stop spotter
stop go2rtc
if [ "$go2rtc" = remove ]; then
	stop nas
	exit
fi

program "$go2rtc" go2rtc
install -m 755 "$here/start.sh" "$folder/start.sh"
[ -f "$folder/go2rtc.yaml" ] || install -m 600 "$here/go2rtc.yaml" "$folder/go2rtc.yaml"
start go2rtc "$folder/start.sh"
if [ $# -gt 1 ]; then
	startSpotter "$2"
fi
startWatch
echo "Settings: $folder/go2rtc.yaml. Logs: $logs"
