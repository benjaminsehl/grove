# Grove

A native Home Assistant app for iPhone, iPad and Apple Watch, made for one house and easy to change into yours.
SwiftUI, for iOS and iPadOS 26 or later and watchOS 27.

It is free for personal use, and its code is here to read and change. It can't be sold or used in a paid app, see
[the licence](LICENSE.md).

## Run it

You need Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
open Home.xcodeproj
```

In the simulator it runs as it is, and opens on a made-up demo house. For an iPhone, first make a file
`Settings.local.xcconfig` with your own IDs, as `Settings.xcconfig` explains, and generate again. Alerts and Apple's
weather need a paid Apple developer membership. Without one, take the lines with `aps-environment`, `time-sensitive` and
`weatherkit` out of `project.yml`.

To use a real house, tap the gear, then Home Assistant, and enter the server's
address and a long-lived access token (in Home Assistant: your profile, then Security). The token is kept in the
Keychain.

You can also give an address for when you're away, such as a Tailscale one. The app tries home first, and moves to
the other by itself when the connection stops answering.

## Make it yours

Floors, rooms and devices come from Home Assistant, so the app works with any house right away: rooms are lists, and
the Home screen goes without a drawing. Everything it can know beyond that is in `MyHouse`. It comes with the demo house, so
change it file by file, in any order:

1. **Draw your floors** in `MyHouse/floor-plans.json`. Name the rooms as Home Assistant does. Then the Home screen shows them.
2. **Say what the code can't know**, in `MyHouse/Facts` and `MyHouse/App`: how the house warms and cools, where people
   leave, where the cameras hang.
3. **Name your scripts and scenes** as in the table below, so that they get their place on the Home screen.
4. **Add pictures**, if you want to go that far: rooms and floors made in 3D. The tools for that aren't here yet.

[MyHouse](MyHouse/README.md) has the details. If your copy is public, remember that it shows your house.

### What Grove looks for in Home Assistant

None of it is needed. What is missing just doesn't show.

| Id | What it does in Grove |
| --- | --- |
| `script.come_home`, `script.leave_home`, `script.go_to_bed`, `script.put_kids_to_bed`, `script.watch_a_movie`, `script.work_out`, `script.have_dinner`, `script.get_ready_for_work` | The everyday scenes on the Home screen. Leaving also turns the heating down |
| `alarm_control_panel.alarm` | Arming and disarming. Its code is in the shared storage, key `grove_alarm`: `{"code": "…"}` |
| `input_text.alarm_room` | The room where the alarm noticed someone |
| `input_boolean.alarm_lights` | Whether your automation switches lights while the alarm is on, as if someone were in |
| `input_boolean.everyone_out` | On while nobody is in, for the heating. Better than phones alone, when someone without one can be home |
| `input_select.who_is_in` | Why that is so: `phone`, `waiting`, `seen`, `unsure` or `empty` |
| `input_text.last_seen_room`, `input_datetime.last_seen_inside` | Where and when someone was seen last |
| Shared storage, key `grove_recorder` | Where the [recorder](Recorder/README.md) is |

The shared storage is Home Assistant's own, set by an administrator with `frontend/set_system_data`.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Shared/Model` | The house, its rooms, lights, fans, heating, speakers and appliances, and `HouseStore`, which the screens read |
| `Shared/HomeAssistant` | The connection, and `HouseBlueprint`, which decides which devices the app shows |
| `Shared/Demo` | The demo house, also used by previews and tests |
| `Shared/FloorPlans` | The shape of each floor, and which drawn room is which Home Assistant room |
| `Shared/Floors` | What a floor's picture holds, and which of its rooms are which |
| `Shared/Recorder` | Asks the house's own recorder for what the cameras saw |
| `Shared/WatchLink` | What the Watch and iPhone say to each other |
| `SharedViews` | Views and colors that every app uses. By day the colors are light, from dusk dark |
| `App` | The iPhone and iPad app |
| `App/Screens/Tabs` | The tabs and their bar, whose icons are drawn in code so they can fill in |
| `App/Screens/Drawer` | The scenes and the few controls beside them on the Home screen: a drawer over the house, or beside it on a wide screen |
| `App/Screens/Settings` | How the first screen shows the house, and the pages behind the gear: this phone and the connection |
| `App/Alerts` | Letting the house alert this iPhone. What is sent, and when, is up to Home Assistant's automations |
| `App/Weather` | The weather at the house from Apple’s WeatherKit, for the pictures of the house. Without it they show Home Assistant’s. Heating always goes by Home Assistant’s. Apple’s mark is on the settings page, because Apple asks for it |
| `App/Presence` | Telling the house when this iPhone leaves and comes home |
| `App/Spotify` | Signing in to Spotify, playlists, search and shared links |
| `App/Room3D` | Rooms you can look around in, drawn with Metal from finished pictures |
| `MyHouse/Rooms` | The modelled rooms, one folder for each room name. Made in Blender with the light worked out ahead of time. Each lamp's light is a film whose frames are the tiles of one picture, so it keeps 10 bits; `App/Room3D/LightPictureReader.swift` reads it. `still.jpg` is for a device that can't |
| `App/House3D` | The outside of the house, which can be turned freely, drawn with Metal |
| `MyHouse/House` | Its shapes in one buffer, and its pictures. The light of the sky, the sun and the lamps is apart, so one set does for every time of day. Made in Blender |
| `App/Demo` | What the demo house's cameras see |
| `App/HouseView` | The floors on the Home screen, as an open dollhouse or from above: a finished picture, with each room’s light added on top. `HouseLighting` gives the whole app the light outside: the pictures, the sky, the weather, and light or dark colors for the pages. Going up, the walls grow from floor to floor, which `Stage` draws on the graphics chip. `Zoom` flies from there into a room |
| `MyHouse/Floors` | Those pictures, one folder for each floor. `base.webp` is the floor in dim light. The app shows it in the light of the sky and of the sun from three sides instead (`sky`, `morning`, `noon`, `evening`, and the same with snow), which `FloorMixer` mixes for the time and the weather. `air.png` is where rain and snow can fall. Each room's file is what its lights add, and `depth.png` says how far away everything is, for the zoom. All floors have the same scale and place, so they line up. In the open dollhouse a room's outline in `floor.json` is what is seen of it, for taps, not its floor. The `-closed` ones have their top on, for under the floor above, and the `-ground` ones are what lies around the Basement. Each room’s file is made for a floor that is dark, as `Nightfall` makes it at night. `car.webp` is the car with its cable, laid over the garage while it is plugged in at home |
| `Scanner` | Scanning rooms and photographing what is in them, for realistic drawings. It has a README of its own |
| `Widgets` | Home Screen and Lock Screen widgets, and Control Center buttons for lights and scenes |
| `Watch` | The Apple Watch app. `House` is its first screen, `Screens` are the pages behind it |
| `MyHouse/Watch` | Small copies of the pictures in `Floors` and `Rooms`, with lit rooms made brighter to stand out. In `floor.json` a room's outline is what is seen of it, not its floor. The floors are HEIC, because a Watch can't read WebP. Make them again when those change |
| `WatchFace` | The complication for the Watch face |
| `Tests` | Tests, with a pretend Home Assistant server |
| `Recorder` | Records the cameras, and spots people in what was recorded. Not part of the app. It has a README of its own |
| `MyHouse` | Everything about one house: pictures, plans, and what the code has to know about it. It has a README of its own. Facts about a house go here, not into the code. `Facts` goes into every app, `App` and `Scanner` only into those |

`Shared` has no screens in it, so every app can use it as it is.

Apple doesn't let a Watch app keep a connection to Home Assistant open, so the Watch asks the iPhone. The iPhone app
wakes in the background, passes the request on and answers with the house as it is now. It also gets camera pictures and
covers, and makes them small enough for a message.

The Watch app opens on the house, as the iPhone app does. Every room works the same way there: a tap or the Crown picks
it, which puts an outline around it, and then the buttons at the bottom switch its lights or go in. A room without
lights can only be entered. Many rooms are smaller than a fingertip, so a tap never switches anything by itself. It
picks the nearest room (`FloorScene+Tap`), and the Crown moves on from there to the room beside it and up through the
floors. A swipe changes floors. While no room is picked, everything else is one tap away, never in one long list:
scenes, cameras, climate and media along the bottom, and the doors, appliances and car behind the lock. On a page the
Crown turns the one value that it is about.
In a debug build, `-demoHouse YES` at launch shows the demo house without an iPhone.

A tap on a lamp in a room's picture switches the real light, and a drag up or down from it dims it. A drag that sets off
sideways looks around instead. `look.json` says where each lamp is, in `spots`: the direction as yaw and pitch, then how
far the lamp reaches around it. While a finger dims a light, in the picture or on a slider, `LightDrag` shows every step
at once and sends the house only as many as it can keep up with. The light then ignores what the house says until just
after the finger lifts, because reports of earlier steps arrive late.

Turning lights on brings them to a level for the time of day, wherever it is done: in the house, a room, a widget or the
Watch. `TimeOfDay` has the times, which match the house's own automations in Home Assistant, and `LightPreset` has the
levels for each kind of room and light. Late in the day, lights that can't dim stay off if others can do the job. At
night only lamps and wall lights come on, faintly. Children's rooms, which go by their name, get there sooner. A slider
or a drag still sets any level. Home Assistant gets it as one `scene.apply` call, so a room comes on together.

A room opens facing the way someone came in, from the house or from the next room, and then turns to its main part: `yaw`
and `pitch` in `look.json`, chosen for the part of a phone's screen that the controls leave open. A drag on the picture
never goes back, not even from the edge of the screen. A swipe on the controls does.

A tap on a doorway goes to the room beyond it. `doors` in `look.json` has the corners of each opening
and the name of the room. All rooms seen through doorways share one extra layer, `next`, and each part of it
follows the real lights beyond the nearest doorway.

A room shows what goes on in it: `moments` in `look.json` say what the picture can show, and `House.moment` when. Its
daylight has the strength and color of the light outside (`HouseLight`), and its windows show the weather. `air` in
`look.json` names the picture that is white wherever someone looks outside. There, the shader takes the leaves off the
trees in winter, lays snow, and lets it rain or snow.

The app opens on the main floor, also when it comes back after five minutes or more. `FloorChoice` keeps the floor until then.

On an iPhone the house is drawn wider than the screen, and a sideways drag moves it. Everything the house can't show is in
`HomeDrawer`, over its lower edge: four scenes for the time of day (`EverydayScene`), and, pulled up, the other scenes, the
doors, the car and the running machines. Amber means that something needs you. An iPad has room for all of it beside the house.

A tap on a room in the house never switches anything. It puts the room's controls in the drawer, in place of the house's,
until a pull down on the drawer or a tap on its handle. Holding the room switches its lights (`RoomPress`), and two taps or a
pinch (`RoomPinch`) go in. A finger that moves, or a second one on the screen (`HouseTouch`), rules out a hold. In a room,
pinching far out goes back.

A room with a picture shows it across the whole screen, with its controls in a drawer like the Home screen's (`PullDrawer`
is behind both). Closed, it only has all the lights together. A room without a picture is a plain list of the same rows.

An iPad that is plugged in with the app open turns into a clock after a minute without a touch. It shows the house
and the everyday scenes, and stays awake until it is unplugged. A tap anywhere but a scene goes back to the app.

The house's alarm is in the drawer. Beside the scenes it only comes just after Leave, and while it is on. Leave never turns
it on by itself. When it goes off, and whom it tells, is up to Home Assistant.

The car comes from Home Assistant's Tesla Fleet integration. Its locks, heater and seat sensor are kept out of the house's
doors, heating and presence. A tap on it in the garage, or on its row among the devices, opens `App/Screens/Car`: the car
from above, with each control beside the part it works on, and what is open or on drawn on the car itself instead of
written. The Watch only shows it. `CarBlueprint` leaves out the
integration's buttons for driving without a key and for the garage door, and they should stay out. Home Assistant
reads the car every ten minutes, and only while it is awake. Opening the page reads it at once, without waking it, and so
does the moment after a change. A change wakes it first, which takes up to half a minute. The app keeps whether the car is
at home, and no other place.

The complication shows what either app saw last, for up to an hour. After that it is only a way into the Watch app.

Widgets and Control Center buttons run outside the app. They read its sign-in and last known house from the app group
in `Settings.xcconfig`, connect for a moment, and stop. Signed out, they have a demo house of their own. A build
without signing has no app group, so signing in fails there.

The large widget draws one floor, and a tap on a room switches its lights. The Lock Screen widgets show the door, the
rooms lit and the temperature. They only open the app, so they can't unlock anything. After an hour without news they
stop showing what they knew.

The Media page plays Spotify through Sonos, which has its own Spotify sign-in, so music starts even when the app isn't
signed in to Spotify. The app's sign-in is only for finding music. In a debug build, `-demoSpotify YES` at launch shows
made-up music without one. Spotify doesn't recommend music to personal apps, so the playlists for each space are
searches for the words in `MusicSpace`. The Client ID in `Settings.xcconfig` comes from Spotify's developer dashboard,
with `grove-spotify://callback` as the redirect address. Only the owner and up to five people added there under User
Management can sign in. Favorites and changed theatre scenes are kept in Home Assistant's shared storage, so every
device has the same ones. Only administrators can change them.

The Cameras tab appears once Home Assistant has a camera, of any make. Pictures come every ten seconds. An open camera
plays its video straight from the house over WebRTC (`DirectVideo`), a second or two behind. When there is no direct
way, or the camera has none, it plays Home Assistant's HLS video, which starts late and runs further behind. With up to
three cameras, the list already starts their videos for its first minute, so that an opened camera has it sooner. An
open camera whose video takes long to start gets a new picture every two seconds. A camera without video keeps showing
pictures, and the sound button only shows when the video has sound. The other cameras are below it. While a camera is
open, an iPad doesn't turn into a clock.

A camera can be two entities in Home Assistant: one with quick pictures, and one with video. They show as one camera
when they are in the same room and the video's name is the other's with "Live" at the end, as in "Porch Camera Live".
A third, set up as an `ffmpeg` camera in Home Assistant's `configuration.yaml`, gives direct video that starts sooner.
It needs the same name, also with more words behind it, and is tried first. A camera that is renamed or moved in the app
keeps its videos, as long as only one camera can be meant: the app then goes by its name or its room alone.

The house's own recorder (`Recorder`) keeps what the cameras saw. Its address is in Home Assistant's shared storage, so
every signed-in device finds it: `frontend/set_system_data` with the key `grove_recorder` and a value such as
`{"url": "http://mac.example.ts.net:1985"}`. Only an administrator can set it, and the app sends the Home Assistant
token there. Once something is recorded, one timeline runs below all cameras (`CameraTimeline`): a drag goes back in
time, a pinch shows more or less of it, and buttons step from event to event. All cameras, and the house, show the same
moment (`PastVideo`). Below a single camera the strip has that camera's pictures, the scissors cut out a clip to share,
and a button keeps people in view (`KeepInView`), with the places that the recorder's Spotter noted. While a finger
moves, small preview films show what was there (`PastPictures`), and once it stops, the recorded video plays on until it
is live again. `Shared/Recorder` talks to the recorder. The demo's recordings are made up.

The room of a child whose naps the recorder's Spotter finds shows them above its controls (`NapsCard`), with the week behind
that (`NapsView`). A nap that is wrong or missing can be set right there, and stays so. The strip of a day has holes where
the camera was away for over ten minutes, because nobody knows whether the child slept then. A sleep that begins before 6 AM or
after 6 PM is no nap. It is a convenience and never says that a child is well or safe.

The Cameras tab can also show the outside of the house in 3D, with each camera at its place. `CameraSpot` has those places
by the camera's name, so a camera with another name is only in the list. When something was noticed, the house turns to it.

## Rules worth knowing

- **Camera pictures are never saved.** They stay in memory, and a picture older than a minute shows its time. The
  recorder's previews and clips are temporary files, deleted when the app starts. Only a clip that someone shares or
  saves leaves the app.
- **Power relays are never switched.** Some wall switches feed smart downlights and must stay on.
  `HouseBlueprint` leaves them out, and commands name exact lights, never a whole area.
- **The app doesn't pretend.** A light that doesn't answer goes back to its last known state, and the app says so.
- **Doors and the car need a slide to unlock.** A lock that is still turning says so, and never shows as locked until it is.
- **The theatre starts one device at a time.** Each is asked on its own, so a projector that is missing or doesn't
  answer never holds up the rest.
- **Media thinks in rooms, not devices.** A tap on an app or a game turns on what that room needs, and the one power
  button above it turns it all off again. Each TV has its own way to open an app: see `ScreenApp`. A TV that doesn't say
  which app is open is taken to be in the one it was last asked for.
- **The phone's volume buttons work in the remote.** iOS only tells how loud the phone is, so `VolumeButtons` puts the
  phone's volume back after every press.
- **The Lock Screen shows one thing.** On iOS 27, `PlayingPublisher` hands the system what plays in the house, and the
  extension in `NowPlaying` sends its buttons straight to Home Assistant, so they work while the app is closed. iOS can
  keep an extension from the network at home, so it needs the away address. The card only follows other remotes while
  the app is open. For more, a server would have to send Apple's push notifications. Simulators refuse such a card.
- **Theatre scenes work with the house's own movie lighting.** Movie, Xbox and Music choose the receiver's input once it
  is awake, and set the lights. After a film, Home Assistant brings the lights back. After the others, the app does.
- **The solid line shows only what was measured.** What is expected is dotted. A heater that
  couldn't be reached leaves a gap in its line.
- **Home Assistant follows the heating plans.** Each heater has one automation, written by `PlanAutomation` with the
  plan stored inside it, so the heating doesn't need a phone. Saving a change replaces that automation. The app never
  makes a new one by itself, because an older schedule could still be running the same heater.
- **Warmer times are when it should be warm by.** With "Start heating early" on, the automation looks every five minutes
  whether the heat has to start, from what the thermostat measures and the plan's `WarmUp`. It never starts more than
  five hours ahead, and leaves a heater that was set by hand alone. Without a recent temperature, the plan's plain times
  are what's left. The app learns from each finished warm-up, and keeps that in the plan.
- **The forecast is a small model of one house.** `HouseHeat` goes by numbers in
  `MyHouse/Facts`, and works out how warm the walls are from the last two days. The ones here are made up.
- **A change for one date teaches the plan.** The same change on three dates becomes the usual.
- **Leave Home turns the heating down at once.** Plans that turn down when everyone is out also listen for
  `script.leave_home`, so they don't wait for the phones. If someone is still in half an hour later, or as soon as the
  house knows, and hasn't set the heater by hand, the usual temperature comes back.
- **Phones don't know about a guest.** When Home Assistant has a switch called `input_boolean.everyone_out`, heating
  plans go by it instead of the phones. An automation of yours keeps it, and
  can look at the cameras and room sensors too. Save each plan again after adding it.
- **An iPhone says who is home.** Settings has it, once for each person's phone. The app registers with Home Assistant's
  mobile app integration, and the person then goes by that phone alone. iOS wakes the app when the phone crosses the
  circle around the house. Within 30 km it also sends the spot every 1.5 km or so, so heating plans can start on the way
  home. Farther out it sends no place at all. It repeats whether it is home at most once an hour, when iOS wakes it or it
  opens. News that doesn't get through is left to iOS for an hour, and after that waits until the phone looks again. The phone has to reach Home Assistant while away, so it needs the away address.
- **Devices are managed here.** Settings, Devices finds, adds, names, moves, fixes and removes them, in `App/Devices`. It
  goes through the setups that Home Assistant's own pages use, so any integration works. It needs an administrator's
  token. It never cancels a setup that Home Assistant started, because the device would not be offered again soon.
- **Apple's sheet adds Matter devices.** The `HomeMatter` extension answers it and passes the code to Home Assistant. Matter
  has to be set up there first.
- **What is recorded is one choice for the whole house.** A camera's page in Settings, Devices has it, when the recorder
  has that camera and can change it. Recording less never deletes older video. A renamed camera is still found by its
  room, as long as it is the only one there.
- **A hub is never removed for one of its devices.** Home Assistant has to allow that device to go alone.
- **Old news says so.** A heater that has reported nothing for three hours shows when it was last heard from.
- **Each device appears once.** Home Assistant can list one TV several times. `MediaPlayer+HomeAssistant` keeps the
  entry that reports the truth.
- **The oldest device is a 2018 iPad Pro.** It stops at iPadOS 26 and has an A12X chip, which is Metal's `Apple5` family.
  Anything newer needs an `if #available` or a `supportsFamily` check, with something to show instead.
- **Private things stay out.** No tokens, photos or real device lists. `MyHouse` shows an invented house here.

## Check a change

```sh
semguard check
xcodebuild test -project Home.xcodeproj -scheme Home -destination 'platform=iOS Simulator,name=iPhone 17'
```

[semguard](https://github.com/leostera/semguard) is the linter: `npm install -g semguard@0.11.0`. Its settings
are in `semguard.toml`, and this project's own rules are in `.semguard/rules`.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE.md): use, change and share it for anything that isn't commercial. What comes from
others is in [CREDITS.md](CREDITS.md).
