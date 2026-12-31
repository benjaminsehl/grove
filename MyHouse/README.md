# My house

Everything here is about one house. It comes with an invented one. Swap any file for yours, and leave the rest.

| File | What it is |
| --- | --- |
| `floor-plans.json` | The shape of each floor, in feet. All floors share one frame, so they line up |
| `Facts/HouseHeat+MyHouse.swift` | How fast the house warms and cools, for the heating forecast |
| `Facts/Alarm+MyHouse.swift` | The rooms people leave through. The alarm finds it no surprise to see someone there |
| `App/CameraSpot+MyHouse.swift` | Where each camera hangs on the 3D house. Empty, the 3D house stays hidden |
| `App/HouseOrbit+MyHouse.swift` | The 3D house's middle, its lot, and where the car stands |
| `Scanner/Building+MyHouse.swift` | The rooms to scan |
| `Scanner/Wanted.json` | What to photograph and measure in each |
| `Rooms`, `Floors`, `House`, `Watch` | Pictures made in 3D. The main README says what each holds. Empty here, so the app draws the plans and shows rooms as lists |

## Floor plans

Name the rooms as Home Assistant does, because a floor is found by its rooms. Call the ground floor "Main floor", so that
the garden knows where the house stands. A room starts inside the outer walls, so that its name is in the middle of it. Each room, wall and window is a box: `x` runs left to right, `y` from the
back of the house to its front, `w` is the width and `d` the depth. For a room that isn't a box, list its other parts in
`extra_room_parts` of that floor, each with the `room` it belongs to.

`site` is the garden. An area with a `room` is one that Home Assistant has as a room, such as the Backyard. `buildings` are
boxes for a garage or a shed.
