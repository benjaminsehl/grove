# Scanner

The part of Grove that gathers everything needed to draw a house: sharp photos of each room with camera
positions, detail photos of the things in it, and tape measurements. It opens from Settings, or from a room's page at
that room. A room lights up in the floor's picture as its photos are taken.

It's a framework, so its names stay apart from the rest of the app. `ScanCover` and `ScanRoom` are all the app uses.

Scanning needs LiDAR, which Pro iPhones and newer iPad Pros have. Without it, there are still photos, notes and sizes.
In the simulator there is no camera, and scanning is hidden unless a debug build is launched with `-showScanning YES`.

`../MyHouse/Scanner/Wanted.json` lists what each room is known to have and what to measure, under `<home>/<floor>/<room>`. A thing
can name its own photos. Otherwise `ThingKind.swift` says which ones its kind needs.

## Get the scans

**Send** on a room's page makes a zip of what is new since the last time, to AirDrop to the Mac. When nothing is
new, it sends the whole room again. Its folders start at the
home, so rooms sent at different times fit together. All of them are also in the Files app, under Grove.

**Scans show the inside of people's homes. Never add them to this repo or upload them to another service.**

## What a room's details hold

`<home>/<floor>/<room>/details/details.json` lists the things in the room with their notes, product links and sizes, and
the room's tape measurements. Each length is in inches, as typed, and in metres. Each photo names its file, the shot it
answers and its size in pixels. The photos are full-size JPEGs in a folder for each thing. Their
EXIF orientation says which way is up. A thing's
`walk-around/` holds scans made by circling it.

## What a scan holds

Scans are in `<home>/<floor>/<room>/<start time>/`. Check a scan's distances against a tape measure before you
trust them, because a phone's LiDAR can be off.

| File | What it is |
| --- | --- |
| `scan.json` | The place, the time, and `depthCheck`: how sure the phone was of its distances just before the scan. Older scans have an `alignment`, which means nothing |
| `raw.json` | Apple's unprocessed RoomPlan data, to build the room again. Often missing, because RoomPlan refuses to save it |
| `room.json` | Walls, doors, windows and furniture, with sizes and positions in metres |
| `room.usdz`, `room-mesh.usdz` | The room as a 3D model |
| `mesh.obj` | Instead of the `room` files when RoomPlan wasn't used: the rough surface LiDAR saw |
| `cameras.jsonl` | One line for each photo. `PhotoRecord.swift` explains each field |
| `frames/` | Photos taken as the phone moves and is steady, with LiDAR distances |
| `stills/` | Close-ups taken with the button |

"Photograph it all" and "Walk around it" take photos at the camera's full resolution, about 12 megapixels. RoomPlan only
allows about 3, so its photos are for finding walls and not for texture. `isSharp` in `scan.json` tells them apart, and
`imageSize` in `cameras.jsonl` says how large each photo is. If the phone can't take a full photo, a video frame is saved
instead, and if a full photo comes without distances, the video frame with them is saved just before it.

Every scan has its own coordinates, starting near zero, so rooms have to be placed next to each other afterwards.

The photos are stored as the sensor sees them, so ones taken with the phone upright look turned on their side. The
camera numbers match them that way.
