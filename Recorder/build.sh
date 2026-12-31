#!/bin/bash
# Puts the recorder into our go2rtc and builds it: ./build.sh <folder> [linux/arm64]. Without a platform it only tests.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=${1:?a folder to build in}
version=v1.11.0
if [ ! -d "$work/go2rtc" ]; then
	mkdir -p "$work"
	module=$(cd "$work" && GOFLAGS=-mod=mod go mod download -json "github.com/AlexxIT/go2rtc@$version" | sed -n 's/.*"Dir": "\(.*\)",*/\1/p')
	cp -R "$module" "$work/go2rtc"
	chmod -R u+w "$work/go2rtc"
	patch -d "$work/go2rtc" -p1 -s < "$here/go2rtc.patch"
	# go2rtc starts its parts from a list in main.go. Ours comes before the one that starts the streams.
	perl -0pi -e 's#("github.com/AlexxIT/go2rtc/internal/)(ring")#$1recorder"\n\t$1$2#; s#(\t\t// Start\n)#\t\t{"recorder", recorder.Init},\n$1#' "$work/go2rtc/main.go"
fi
rm -rf "$work/go2rtc/internal/recorder"
cp -R "$here/recorder" "$work/go2rtc/internal/recorder"
cd "$work/go2rtc"
go vet ./internal/recorder
go test -race ./internal/recorder
if [ $# -gt 1 ]; then
	CGO_ENABLED=0 GOOS=${2%/*} GOARCH=${2#*/} go build -trimpath -ldflags "-s -w" -o "$work/go2rtc-grove" .
	ls -l "$work/go2rtc-grove"
fi
