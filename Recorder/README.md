# Recorder

Records the house's cameras around the clock, so Grove can go back in time. Its parts:

| Folder | What it is |
| --- | --- |
| `recorder` | A part for [go2rtc](https://github.com/AlexxIT/go2rtc), in Go. go2rtc already holds the connection to each camera, so recording needs no second one, and no picture is ever decoded |
| `Spotter` | A Mac program, in Swift, that finds people, cats and dogs in what was recorded, with Apple's Vision on the Neural Engine. It must run on the Mac itself, because a virtual machine can't reach the Neural Engine |
| `Mac` | Runs both straight on the Mac, from login |
| `go2rtc.patch` | Our changes to go2rtc 1.11.0: full pictures on request, instant starts, and packets in order |

## Build it

You need Go, and ffmpeg for the tests.

```sh
./build.sh /tmp/recorder                 # patches go2rtc, puts the recorder in, tests it
./build.sh /tmp/recorder linux/arm64     # and builds /tmp/recorder/go2rtc-grove for Home Assistant
cd Spotter && swift build -c release && .build/release/spotter look picture.jpg
```

## Set it up

In `go2rtc.yaml`. Without `folder` and `cameras` nothing is recorded.

```yaml
recorder:
  folder: /media/grove
  archive: /Volumes/grove   # optional: a folder on another disk, such as a connected NAS
  cameras:                  # names of streams, H.264 with AAC or Opus sound
    Hall: sound             # picture and sound
    Porch: picture
    Nursery: live           # nothing, but it can be turned on in the app
  listen: ":1985"
  home_assistant: http://127.0.0.1:8123
  naps: {Nursery: Sam}      # optional: a camera that watches a child sleep, and its name
  notify: [mobile_app_phone] # who hears that the child woke, by their notify services in Home Assistant
  apple: {key: "${PUSH_KEY}", key_id: ABC123DEFG, team: DEF123GHIJ, app: com.example.App} # optional: alerts in Grove
  indoors: {Hall: Hall} # optional: cameras inside, and their rooms, for who is in
  keep_days: 7
  keep_here_hours: 1        # optional: what is in the archive too goes from here after this, not only when room is short
  keep_free_gb: 20          # deletes the oldest video before a disk has less than this left
```

With an archive, every finished file is copied there within a minute, and also stays here while there is room. The index
and the preview films only stay here. Recording never waits for the archive: while it is away, files wait here, and what
was only there is missing from the timeline until it is back. Here only video goes that was copied already. Only below
5 GB does other video go too, or below half of `keep_free_gb` if that is less, and the log says so. The newest twenty minutes
stay even then, because they are copied soon.
The recorder writes to the archive only if it is a different disk, because a NAS that is away can leave an empty folder.

go2rtc also needs `ffmpeg` in its path, for the preview films. A camera at 2 Mbit/s takes about 22 GB a day.

On an M1 the Spotter needs about 6 ms of processor time for each picture, two a second for each camera. On the processor
alone it would be about 32 ms.

## How it records

A camera sends a full picture every few seconds, and the pictures between build on it. One full picture and what follows
is a *piece*. Each piece is added to the end of an MP4 file, in two parts: the full picture alone, then the rest with its
sound. So a file is never unfinished, and pulling the plug loses at most the piece that was arriving.

- `20270115-28800.mp4` holds up to ten minutes, named by the day and the second it began (UTC). Any player opens it.
- `20270115.idx` has 32 bytes for each piece of the day: when, where in which file, and how much moved. Finding a moment
  is a binary search in it.
- `preview` has a small film of every ten minutes, made of the full pictures only, for dragging through the day.

The camera counts time by its own clock and `camera.go` places it by ours. Small differences are taken away a little at
a time. Sound arrives in bursts and up to half a second late, so a piece waits for the end of its sound, and the least
late sound tells when all of it was made.

## What it answers

All of it needs a Home Assistant token, as `Authorization: Bearer`, which the recorder checks by asking Home Assistant.
Times are milliseconds since 1970.

| Request | Answer |
| --- | --- |
| `GET /cameras` | Each camera's `name`, its `mode` (`live`, `picture` or `sound`), and the `start` and `end` of its video |
| `GET /missing?minutes=` | The names of cameras that recorded less than half of that time, one on each line |
| `PUT /{camera}/mode` | Changes it, with `{"mode": "picture"}`, and answers with the camera. This is kept in `modes.json` and counts more than `go2rtc.yaml` |
| `GET /{camera}/timeline?from=&to=&n=` | When there is video, and how much moved in each of `n` parts |
| `GET /{camera}/play.m3u8?from=&to=` | HLS playlist, for Apple's player. `keys=1` for the full pictures only. With `to` in the future it grows as the camera records |
| `GET /{camera}/clip.mp4?from=&to=` | One MP4, to share |
| `GET /{camera}/picture.mp4?at=` | The full picture at or before a time |
| `GET /{camera}/films` | The preview films |
| `GET /{camera}/pieces?after=` | Waits until something new is recorded |
| `GET /{camera}/naps?from=&to=` | A child's naps: `asleep`, `woke` (missing while it sleeps) and `slept`, the time without breaks |
| `PUT /{camera}/nap` | Sets one right: `asleep` and `woke`, with `from` and `to` of the nap as it was shown, or `gone` when there was none. What the Spotter finds never replaces it |
| `PUT /{camera}/watched` | For the Spotter: `until` when it looked at everything |
| `PUT /{camera}/naps`, `POST /push` | For the Spotter: what it found, and a notification for the phones in `notify` |
| `POST /notify` | For Home Assistant, without its token: one alert for one iPhone, see Alerts |
| `GET /moments?from=&to=`, `PUT /moments` | Who was where and when, written by the Spotter |

## Naps

For a camera in `naps`, the Spotter also notes a few numbers for each piece: how much moved and where, how tall the
tallest person looked, and how long a child was heard, by Apple's sound classifier. They stay on the Mac for 30 days, in
`~/Library/Application Support/Grove Video/naps`. `NapReader` reads them as naps:

- Something large that moves, or a grown person, is a visit. A nap can only begin after one, or go on through one.
- The detector that finds people also finds the child in bed. A room where it finds nobody is empty, unless the child is heard there
  before the next visit. Then the child slept since the last one.
- Ten calm minutes are sleep, from when they began. Busy for half of three minutes is awake.
- When the camera was away, nobody knows, so it is neither. Calm on both sides of up to an hour of that, without a visit,
  is one sleep.
- A tall thing that never moves, such as a curtain, is no visitor, even when the detector takes it for one.

`spotter naps ROOM` reads them again with the rules as they are now. Its limits may need changing for another room.

On an M1 this takes the Spotter to about 5% of one core for that camera, half of it for the sound.

This is a convenience and not a baby monitor: a push can come late, wrongly or not at all.

## Alerts

Home Assistant can alert Grove on an iPhone like any phone, with `notify.mobile_app_grove_on_…`. It sends the alert to
`/notify` here, and this passes it on to Apple, signed with the push key of Grove's developer account.

1. Make a key for Apple Push Notifications service at <https://developer.apple.com/account/resources/keys/list>, for
   Production. Its `.p8` file can be downloaded only once.
2. Put it in the Keychain on one line, and fill in `apple`. Through a pipe, no other program sees it:
   `printf 'add-generic-password -U -s grove-video -a PUSH_KEY -w "%s"\n' "$(grep -v -- ----- AuthKey_*.p8 | tr -d '\n')" | security -i`
3. Add `push` to the value of `grove_recorder` in Home Assistant's shared storage: this address as Home Assistant
   itself reaches it, such as `http://mac.local:1985/notify`. Until it is there, Grove asks nobody about notifications.

An iPhone whose owner Grove knows (Settings, who's home) then signs up by itself when Grove opens. Builds from Xcode never
do, because Apple takes their alerts elsewhere. Home Assistant sends no token here, so whoever knows an iPhone's push
token can alert that iPhone.

## Who is in

For the cameras in `indoors`, Home Assistant gets two events, and never a picture. They need a token of an administrator.

- `grove_person`, with the `room` and `at` in seconds since 1970, when a person is there. Twice a minute at most.
- `grove_watching`, every few minutes while every one of them that is recorded was looked at, and sent at least
  three quarters of the last five minutes. Without it, seeing nobody
  means nothing.

What becomes of them is up to Home Assistant's automations.

## What it can't do yet

- It finds no cars and no packages. Vision has no detector for them, so they need another model.
- How much moved is guessed from the size of the pictures, which is only tried on pretend cameras.
