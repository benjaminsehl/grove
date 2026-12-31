# The cameras, straight on the Mac

Runs go2rtc with the recorder, and the Spotter beside it, on the Mac itself instead of in Home Assistant's virtual
machine. The Neural Engine and the Mac's video hardware can't be reached from the virtual machine. Home Assistant stays
where it is, and reads each camera from here.

With four pretend cameras, all recording, an M1 uses about 4% of
one core for go2rtc and 6% for their sound.

## Install

You need Homebrew's ffmpeg.

```sh
../build.sh /tmp/recorder darwin/arm64
(cd ../Spotter && swift build -c release)
./install.sh /tmp/recorder/go2rtc-grove ../Spotter/.build/release/spotter
```

Both start at login and again when they stop. Run it again to update: settings, secrets and recordings stay.
`./install.sh spotter <program>` updates only the Spotter, without a gap in the recordings. `./install.sh remove` stops
them. Leave the Spotter out while nothing is recorded.

They live in `~/Library/Application Support/Grove Video`. Change `go2rtc.yaml` there, then restart it with
`launchctl kickstart -k gui/$UID/grove.video.go2rtc`.

When one of them is down or keeps crashing, or most of a camera's last ten minutes is missing, Home Assistant shows a
notification, and `binary_sensor.grove_video_go2rtc`, `…_spotter` or `…_cameras` is on. `watch.sh` looks every five
minutes.

## Recordings on the NAS

Connect to the folder once in the Finder (Go > Connect to Server) and let it remember the password in the Keychain. Then:

```sh
./install.sh nas smb://media.local/Security
```

It is connected at login, and again within a minute when it was gone. In `go2rtc.yaml` it is `archive: /Volumes/Security`.

## Secrets

`go2rtc.yaml` has only names, like `${PORCH_CAMERA}`. `start.sh` looks each one up in the Keychain, and go2rtc shows
`***` in its place. To add one, without it ending up in the shell's history (it asks for the value):

```sh
security add-generic-password -U -s grove-video -a RTSP_PASSWORD -w
```

| Name | What it is |
| --- | --- |
| `RTSP_PASSWORD` | A password Home Assistant uses to read the cameras. The user name is `grove` |
| `PUSH_KEY` | Apple's key for alerts in Grove, see Alerts in `../README.md` |
| `PORCH_CAMERA` | The camera's whole `homekit://` address, with its pairing key. One for each camera |

## Good to know

- macOS asks once whether go2rtc may reach the local network. Without it no camera answers. It asks
  again after an update if there was no Apple Development certificate to sign with.
- It may also ask whether go2rtc may use files on a network volume. Without it nothing reaches the NAS.
- A HomeKit camera sends video to only one of them at a time. While Home Assistant's own go2rtc app has the camera,
  nothing arrives here, and there is no error.
- It runs while this user is logged in, and not while the Mac sleeps.
- Only RTSP (port 8554) and the recorder (port 1985) can be reached from other devices, and both need a password or token.
