import Foundation

extension House {
    private static let demoSunrise = Calendar.current.date(bySettingHour: 7, minute: 50, second: 0, of: .now)
    private static let demoSunset = Calendar.current.date(bySettingHour: 16, minute: 47, second: 0, of: .now)

    /// Made-up lights in rooms the floor plans know. Real device names stay out of the repo.
    static let demo = House(
        floors: [
            Floor(id: "upstairs", name: "Upstairs", rooms: [
                Room(id: "bedroom", name: "Bedroom", lights: [
                    Light(id: "bedroom.ceiling", name: "Ceiling", isDimmable: true, state: .off),
                    Light(id: "bedroom.left", name: "Left Lamp", isDimmable: true, state: .on(brightness: 0.3)),
                    Light(id: "bedroom.right", name: "Right Lamp", isDimmable: true, state: .unreachable),
                ], scenes: [], fans: [
                    Fan(
                        id: "bedroom.purifier", name: "Purifier", state: .on, speedStep: 0.05,
                        presets: ["auto", "night"], preset: "night", dust: 2, filterLeft: 0.8
                    ),
                ]),
                Room(id: "bathroom", name: "Bathroom", lights: [
                    Light(id: "bathroom.main", name: "Main Lights", isDimmable: true, state: .off),
                    Light(id: "bathroom.mirror", name: "Mirror", isDimmable: false, state: .off),
                ], scenes: [], fans: [Fan(id: "bathroom.fan", name: "Exhaust Fan", state: .off)]),
                Room(id: "landing", name: "Landing", lights: [
                    Light(id: "landing.pendant", name: "Pendant", isDimmable: false, state: .off),
                ], scenes: []),
                Room(id: "library", name: "Library", lights: [
                    Light(id: "library.lamp", name: "Reading Lamp", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "bunk", name: "Bunk Room", lights: [
                    Light(id: "bunk.lamp", name: "Lamp", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "guest", name: "Guest Room", lights: [
                    Light(id: "guest.lamp", name: "Lamp", isDimmable: true, state: .off),
                ], scenes: []),
            ]),
            Floor(id: "main", name: "Main", rooms: [
                Room(id: "kitchen", name: "Kitchen", lights: [
                    Light(id: "kitchen.pendants", name: "Island Pendants", isDimmable: true, state: .on(brightness: 0.8), colors: LightColor.allCases, color: .warm),
                    Light(id: "kitchen.counter", name: "Counter Task Light", isDimmable: true, state: .on(brightness: 0.5)),
                ], scenes: []),
                Room(id: "living", name: "Living Room", lights: [
                    Light(id: "living.lamp", name: "Reading Lamp", isDimmable: true, state: .off, colors: LightColor.allCases),
                    Light(id: "living.shelf", name: "Shelf Lights", isDimmable: true, state: .off),
                    Light(id: "living.pendant", name: "Pendant", isDimmable: true, state: .on(brightness: 0.8)),
                ], scenes: [HouseScene(id: "movie", name: "Watch a Movie")]),
                Room(id: "study", name: "Study", lights: [
                    Light(id: "study.lamp", name: "Lamp", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "laundry", name: "Laundry", lights: [
                    Light(id: "laundry.ceiling", name: "Main Lights", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "hall", name: "Hall", lights: [
                    Light(id: "hall.pendant", name: "Pendant", isDimmable: true, state: .off),
                ], scenes: []),
            ]),
            Floor(id: "basement", name: "Basement", rooms: [
                Room(id: "theatre", name: "Theatre", lights: [
                    Light(id: "theatre.ceiling", name: "Theatre Lights", isDimmable: true, state: .off),
                    Light(id: "theatre.sconces", name: "Sconces", isDimmable: true, state: .on(brightness: 0.4)),
                ], scenes: []),
                Room(id: "office", name: "Office", lights: [
                    Light(id: "office.ceiling", name: "Office Lights", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "gym", name: "Gym", lights: [
                    Light(id: "gym.ceiling", name: "Gym Lights", isDimmable: false, state: .off, colors: LightColor.allCases),
                ], scenes: [], fans: [
                    Fan(
                        id: "gym.fan", name: "Fan", state: .on, speed: 0.6, speedStep: 0.1,
                        presets: ["Auto", "Normal"], preset: "Normal",
                        heater: Climate(
                            id: "gym.fan.heat", name: "Gym", kind: .fan, range: 1...37, step: 1, current: 21.2,
                            activity: .cooling, setting: ClimateSetting(mode: .cool, warmTo: 21)
                        ),
                        dust: 1, filterLeft: 0.5
                    ),
                ]),
            ]),
            Floor(id: "outside", name: "Outside", rooms: [
                Room(id: "backyard", name: "Backyard", lights: [
                    Light(id: "backyard.lanterns", name: "Lanterns", isDimmable: true, state: .off),
                ], scenes: []),
                Room(id: "porch", name: "Porch", lights: [
                    Light(id: "porch.sconces", name: "Sconces", isDimmable: false, state: .off),
                ], scenes: []),
            ]),
        ],
        scenes: [
            HouseScene(id: "leave", name: "Leave", lastRun: .now - 26 * 3600),
            HouseScene(id: "bedtime", name: "Sleep", lastRun: .now - 11 * 3600),
            HouseScene(id: "arrive", name: "Arrive"),
            HouseScene(id: "kidsBedtime", name: "Bedtime"),
            HouseScene(id: "workout", name: "Work out"),
            HouseScene(id: "dinner", name: "Have Dinner"),
            HouseScene(id: "work", name: "Go to work"),
            HouseScene(id: "focus", name: "Focus"),
        ],
        climate: [
            Climate(
                id: "main.heat", name: "Living Room", kind: .thermostat, range: 5...35, current: 21,
                setting: ClimateSetting(mode: .auto, warmTo: 20, coolTo: 26),
                schedule: HeatingSchedule(id: "main.schedule", isRunning: false, plan: .demoHouse),
                room: "living"
            ),
            Climate(
                id: "bathroom.floor", name: "Bathroom", kind: .floor, current: 19,
                setting: ClimateSetting(mode: .off, warmTo: 28),
                schedule: HeatingSchedule(id: "bathroom.schedule", isRunning: true, plan: .demoFloor), room: "bathroom"
            ),
            Climate(
                id: "hall.floor", name: "Hall", kind: .floor, current: 24, activity: .heating,
                setting: ClimateSetting(mode: .heat, warmTo: 28),
                schedule: HeatingSchedule(id: "hall.schedule", isRunning: true, plan: .demoFloor), room: "hall"
            ),
            Climate(
                id: "theatre.heat", name: "Theatre", kind: .baseboard, current: 18.4, activity: .heating,
                setting: ClimateSetting(mode: .heat, warmTo: 19),
                schedule: HeatingSchedule(id: "theatre.schedule", isRunning: true, plan: .demoBaseboard), room: "theatre"
            ),
            Climate(
                id: "gym.heat", name: "Gym", kind: .baseboard, current: 20.5,
                setting: ClimateSetting(mode: .heat, warmTo: 18), room: "gym"
            ),
            Climate(id: "guest.heat", name: "Guest Room", kind: .baseboard),
        ],
        players: [
            MediaPlayer(
                id: "kitchen.speaker", name: "Kitchen", kind: .speaker, state: .playing, volume: 0.25,
                title: "Demo Song", artist: "Made-up Band", artwork: demoArtwork, progress: demoProgress,
                leader: "kitchen.speaker", room: "kitchen"
            ),
            MediaPlayer(
                id: "living.speaker", name: "Living Room", kind: .speaker, state: .playing, volume: 0.3,
                title: "Demo Song", artist: "Made-up Band", artwork: demoArtwork, progress: demoProgress,
                leader: "kitchen.speaker", room: "living"
            ),
            MediaPlayer(
                id: "gym.speaker", name: "Gym", kind: .speaker, state: .idle, volume: 0.2, leader: "gym.speaker", room: "gym"
            ),
            MediaPlayer(id: "office.speaker", name: "Office", kind: .speaker, leader: "office.speaker", room: "office"),
            MediaPlayer(
                id: "theatre.receiver", name: "Home Theater", kind: .receiver, state: .idle, volume: 0.4,
                source: "TV Audio", sources: ["Apple TV", "HEOS Music", "TV Audio", "Xbox"]
            ),
            MediaPlayer(
                id: "theatre.streamer", name: "Theatre Apple TV", kind: .streamer, system: .appleTV, state: .paused, title: "A Trip to the Moon",
                sources: ["Disney+", "Infuse", "Netflix", "Plex", "Prime Video", "TV", "YouTube"],
                remote: "theatre.remote", room: "theatre"
            ),
            MediaPlayer(
                id: "theatre.console", name: "Theatre Xbox", kind: .console, system: .xbox, state: .off, remote: "console.remote", room: "theatre"
            ),
            MediaPlayer(
                id: "living.tv", name: "Living Room TV", kind: .tv, system: .samsung, state: .off, volume: 0.2,
                remote: "living.remote", room: "living"
            ),
            MediaPlayer(
                id: "gym.tv", name: "Gym TV", kind: .tv, system: .android, state: .off, volume: 0.2, canSetVolume: false,
                remote: "gym.remote", room: "gym"
            ),
        ],
        doors: [Door(id: "hall.door", name: "Front Door", state: .locked, since: .now - 2 * 3600)],
        alarm: Alarm(id: "alarm", state: .off, lights: .init(id: "alarm.lights", isOn: false)),
        cameras: [
            Camera(id: "porch.camera", name: "Front Door", video: "porch.camera", room: "porch"),
            Camera(id: "hall.camera", name: "Hall", video: "hall.camera", room: "hall"),
            Camera(id: "backyard.camera", name: "Backyard", video: "backyard.camera", room: "backyard"),
        ],
        projector: Projector(id: "theatre.projector", state: .off),
        appliances: [
            Appliance(id: "dishwasher", kind: .dishwasher, state: .busy("Running"), finish: .now + 48 * 60),
            Appliance(id: "washer", kind: .washer, state: .busy("Rinsing"), finish: .now + 22 * 60),
            Appliance(id: "dryer", kind: .dryer, state: .finished, finish: .now - 35 * 60),
        ],
        car: Car(
            id: "car", name: "Car", battery: 0.62, range: 356, charging: .charging, fullAt: .now + 95 * 60, isLocked: true,
            inside: 8, isHome: true, limit: 0.8, isClimateOn: false, target: 21, isDefrosting: false, isOnGuard: false,
            controls: Dictionary(uniqueKeysWithValues: Car.Control.allCases.map { ($0, "car.\($0.rawValue)") })
        ),
        outdoors: Outdoors(degrees: -4, day: .cold),
        sunset: demoSunset, sunrise: demoSunrise, isEveryoneOut: false, isSomeoneSeen: true
    )

    private static let demoArtwork = Bundle.main.url(forResource: "demo-album", withExtension: "png")?.absoluteURL
    private static let demoProgress = SongProgress(duration: 245, position: 62, reported: .now)

    /// The favorite that starts with a scene, by its name.
    static let demoSceneMusic: [HouseScene.ID: String] = ["dinner": "Dinner", "workout": "Workout"]

    static let demoSceneEffects: [HouseScene.ID: [String: DeviceState]] = {
        let reachable = demo.lights.filter { $0.state != .unreachable }
        let allOff = Dictionary(uniqueKeysWithValues: reachable.map { ($0.id, DeviceState.light(.off)) })
        return [
            "leave": allOff.merging(["hall.door": .door(.locked)]) { $1 },
            "bedtime": allOff.merging(["bedroom.left": .light(.on(brightness: 0.2)), "hall.door": .door(.locked)]) { $1 },
            "arrive": ["hall.pendant": .light(.on(brightness: 0.7)), "kitchen.pendants": .light(.on(brightness: 0.8))],
            "dinner": [
                "living.pendant": .light(.on(brightness: 0.35)), "kitchen.pendants": .light(.on(brightness: 0.1)),
                "kitchen.counter": .light(.off), "living.lamp": .light(.on(brightness: 0.4)),
                "backyard.lanterns": .light(.on(brightness: 0.4)),
            ],
            "workout": ["gym.ceiling": .lit(LightSetting(color: .red)), "gym.fan": .fan(.speed(1))],
            "focus": ["living.lamp": .light(.on(brightness: 1)), "living.shelf": .light(.off)],
            "movie": ["living.lamp": .light(.off), "living.shelf": .light(.on(brightness: 0.15))],
        ]
    }()
}
