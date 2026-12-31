enum HouseCommand: Codable, Equatable, Sendable {
    case turnOn([Light.ID])
    case turnOff([Light.ID])
    /// Turns lights on, each in its own way.
    case light([Light.ID: LightSetting])
    case dim([Light.ID], to: Double)
    case setColor(Light.ID, LightColor)
    case setMode(Climate.ID, ClimateSetting)
    case setTemperature(Climate.ID, ClimateSetting)
    case setSchedule(String, isRunning: Bool)
    case setMedia(MediaPlayer.ID, MediaChange)
    /// Turns a player on through another entry.
    case start(MediaPlayer.ID, through: String)
    /// Has a TV that shows a painting go on to its apps, through its art switch.
    case leaveArt(MediaPlayer.ID, through: String)
    /// Has a TV go back to its painting, through its art switch. It does nothing while an app is open.
    case showArt(MediaPlayer.ID, through: String)
    case next(MediaPlayer.ID)
    case previous(MediaPlayer.ID)
    /// Goes to a second in the song.
    case seek(MediaPlayer.ID, to: Double)
    /// Replaces what a group of speakers plays.
    case play(Music, on: MediaPlayer.ID)
    case shuffle(MediaPlayer.ID, Bool)
    /// Opens an app on a streaming box, which doesn't always say that it did.
    case open(app: String, on: MediaPlayer.ID)
    /// Opens an app on a TV by the number or link that the TV knows it by.
    case openApp(at: String, on: MediaPlayer.ID, through: String? = nil)
    /// Starts a game on a console that is awake.
    case launch(Game, on: MediaPlayer.ID)
    /// Presses a button through a player's `remote`.
    case press(RemoteButton, on: String, MediaPlayer.System)
    /// Plays or pauses a screen that doesn't say which of the two it is doing.
    case togglePlaying(MediaPlayer.ID)
    /// One step louder or softer.
    case stepVolume(MediaPlayer.ID, isLouder: Bool)
    case setProjector(Projector.ID, isOn: Bool)
    case lock(Door.ID)
    case unlock(Door.ID)
    /// Turns the alarm on, with time to get out.
    case arm(Alarm.ID)
    case disarm(Alarm.ID)
    case setAlarmLights(String, isOn: Bool)
    case setFan(Fan.ID, FanChange)
    /// Asks something of the car through one of its entities.
    case setCar(Car.ID, CarChange, through: String)
    /// Has Home Assistant read the car now.
    case readCar(through: String)
    case run(HouseScene.ID)
    /// Keeps a script that is still busy from going on.
    case stopScript(String)
    /// Notes how some lights are, to bring them back later with `restoreLights`.
    case rememberLights([Light.ID])
    case restoreLights
    case forgetLights

    /// The states this command should lead to. What a scene, a remote or the next song brings isn't known in advance.
    var expectedStates: [String: DeviceState] {
        switch self {
        case .turnOn(let ids): Self.all(ids, .on(brightness: nil))
        case .turnOff(let ids): Self.all(ids, .off)
        case .light(let settings): settings.mapValues(DeviceState.lit)
        case .dim(let ids, let brightness): Self.all(ids, .on(brightness: brightness))
        case .setColor(let id, let color): [id: .color(color)]
        case .setMode(let id, let setting):
            // Each mode keeps its own temperatures, so only the mode itself is known.
            [id: .climate(ClimateSetting(mode: setting.mode))]
        case .setTemperature(let id, let setting): [id: .climate(setting)]
        case .setSchedule(let id, let isRunning): [id: .schedule(isRunning: isRunning)]
        case .setMedia(let id, let change): [id: .media(change)]
        case .start(let id, _), .leaveArt(let id, _): [id: .media(.power(true))]
        case .showArt(let id, _): [id: .media(.power(false))]
        case .lock(let id): [id: .door(.locked)]
        case .unlock(let id): [id: .door(.unlocked)]
        case .arm(let id): [id: .alarm(.leaving)]
        case .disarm(let id): [id: .alarm(.off)]
        case .setAlarmLights(let id, let isOn): [id: .alarmLights(isOn: isOn)]
        case .setProjector(let id, let isOn): [id: .projector(isOn ? .on : .off)]
        case .setFan(let id, let change): [id: .fan(change)]
        case .setCar(let id, let change, _): change.hasResult ? [Car.key(of: change.control, on: id): .car(change)] : [:]
        case .run, .stopScript, .next, .previous, .seek, .press, .togglePlaying, .stepVolume, .play, .open, .openApp, .launch, .shuffle, .readCar, .rememberLights, .restoreLights, .forgetLights: [:]
        }
    }

    /// Heaters, purifiers and the car answer through the internet, TVs take a while to start and a lock has to turn, so they get longer than a light.
    var isSlow: Bool {
        switch self {
        case .setMode, .setTemperature, .setMedia(_, .power), .setMedia(_, .source), .start, .leaveArt, .showArt, .setProjector, .setFan,
             .lock, .unlock, .setCar: true
        case .turnOn, .turnOff, .light, .dim, .setColor, .setSchedule, .setMedia, .next, .previous, .seek, .play, .open, .openApp, .launch, .shuffle,
             .press, .togglePlaying, .stepVolume, .run, .stopScript, .readCar, .rememberLights, .restoreLights, .forgetLights,
             .arm, .disarm, .setAlarmLights: false
        }
    }

    private static func all(_ ids: [Light.ID], _ state: LightState) -> [String: DeviceState] {
        Dictionary(uniqueKeysWithValues: ids.map { ($0, .light(state)) })
    }
}
