#!/bin/bash
# Starts go2rtc with its secrets from the Keychain. launchd runs this, and runs it again when it stops.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/bin:/bin" # ffmpeg is Homebrew's

for name in $(sed '/^[[:space:]]*#/d' go2rtc.yaml | grep -o '\${[A-Z0-9_]*}' | tr -d '${}' | sort -u); do
	if ! value=$(security find-generic-password -s grove-video -a "$name" -w 2>/dev/null); then
		echo "$name is not in the Keychain, see README.md"
		exit 1
	fi
	export "$name=$value"
done
exec ./go2rtc -config go2rtc.yaml
