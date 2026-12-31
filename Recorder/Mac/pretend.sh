#!/bin/bash
# ./pretend.sh <go2rtc> <folder> <address of Home Assistant>    makes four pretend cameras, to try the package without a
# real one. It writes <folder>/go2rtc.yaml for the package, and runs the cameras until you stop it.
set -euo pipefail
go2rtc=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
mkdir -p "$2" && cd "$2"

# Made once and then only copied, so the cameras hardly use the processor. A full picture every 5 seconds, like a real one.
[ -f camera.mp4 ] || ffmpeg -v error -f lavfi -i testsrc2=s=1920x1080:r=20,noise=alls=12:allf=t -f lavfi -i sine=r=16000 -t 60 \
	-c:v libx264 -preset veryfast -bf 0 -pix_fmt yuv420p -g 100 -sc_threshold 0 -b:v 2M -maxrate 2M -bufsize 2M -c:a aac camera.mp4

{
	echo 'api: {listen: "127.0.0.1:31984"}'
	echo 'rtsp: {listen: "127.0.0.1:38554"}'
	echo 'webrtc: {listen: ""}'
	echo 'srtp: {listen: ""}'
	echo 'streams:'
	for n in 1 2 3 4; do echo "  Test$n: 'exec:ffmpeg -v error -re -stream_loop -1 -i camera.mp4 -c copy -f rtsp {output}'"; done
} > cameras.yaml

{
	echo 'app: {modules: [api, rtsp, mp4, mjpeg, homekit, exec, ffmpeg, recorder, srtp]}'
	echo 'api: {listen: "127.0.0.1:1984"}'
	echo 'rtsp: {listen: ":8554", username: grove, password: "${RTSP_PASSWORD}"}'
	echo 'streams:'
	for n in 1 2 3 4; do
		echo "  Test${n}_RAW: rtsp://127.0.0.1:38554/Test$n#keyframe=resetup"
		echo "  Test$n:"
		echo "    - rtsp://127.0.0.1:8554/Test${n}_RAW#media=video#keyframe=resetup#gop=1"
		echo "    - ffmpeg:Test${n}_RAW#audio=opus#input=rtsp"
	done
	echo 'preload: {Test1: "video&audio", Test2: "video&audio", Test3: "video&audio", Test4: "video&audio"}'
	echo 'recorder:'
	echo "  folder: $PWD/recordings"
	echo '  archive: /Volumes/Security'
	echo '  cameras: {Test1: sound, Test2: sound, Test3: sound, Test4: sound}'
	echo "  home_assistant: $3"
	echo '  keep_days: 1'
	echo '  keep_free_gb: 8'
} > go2rtc.yaml
exec "$go2rtc" -config cameras.yaml
