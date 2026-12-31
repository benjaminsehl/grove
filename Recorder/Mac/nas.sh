#!/bin/bash
# nas.sh smb://<nas>/<folder>    connects the NAS folder if it isn't. launchd runs this every minute.
# The password is the one the Finder keeps in the Keychain.
set -euo pipefail
address=${1#smb://}
host=${address%%/*}
host=${host##*@}
mount | grep -qF " on /Volumes/${address##*/} (" && exit
nc -z -G 3 "$host" 445 2>/dev/null || exit 0 # asleep or away: a try would only open a window with an error
osascript -e 'on run {address}' -e 'mount volume address' -e 'end run' "smb://$address" > /dev/null
