/// The state a command should lead to, for any kind of device.
enum DeviceState: Equatable, Sendable {
    case light(LightState)
    /// On, about like this. Home Assistant may be setting the brightness too, so being on is enough.
    case lit(LightSetting)
    case color(LightColor)
    case climate(ClimateSetting)
    case media(MediaChange)
    case schedule(isRunning: Bool)
    case door(Door.State)
    case alarm(Alarm.State)
    case alarmLights(isOn: Bool)
    case projector(Projector.State)
    case fan(FanChange)
    case car(CarChange)
}
