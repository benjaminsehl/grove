import SwiftUI

/// The theatre, with one tap to start or stop it.
struct TheatreBar: View {
    let theatre: Theatre

    var body: some View {
        ControlBar(symbol: "play.tv.fill", name: "Theatre", detail: status, page: .theatre) { TheatrePower(theatre: theatre) }
    }

    /// Its button already says whether it is on.
    private var status: String? {
        theatre.reachableNames.isEmpty ? "Offline" : theatre.isOn ? theatre.streamer?.title : nil
    }
}

struct FanBar: View {
    let fan: Fan
    @Environment(HouseStore.self) private var store

    var body: some View {
        ControlBar(
            symbol: "fan.fill", name: fan.name, detail: fan.status,
            page: fan.hasSettings ? .fan(fan.id) : nil
        ) {
            Toggle(fan.name, isOn: Binding { fan.isOn } set: { store.set(.power($0), on: fan) })
                .labelsHidden()
                .disabled(fan.state == .unreachable)
                .sensoryFeedback(.selection, trigger: fan.isOn)
        }
    }
}

/// A heated floor or a baseboard, with its temperature, or a switch while it is off.
struct HeaterBar: View {
    let heater: Climate
    let name: String
    @Environment(HouseStore.self) private var store

    var body: some View {
        ControlBar(symbol: "heat.waves", name: name, detail: heater.detail, page: .heater(heater.id)) {
            if let setting = heater.setting {
                if setting.mode != .off, let warmTo = setting.warmTo {
                    TemperatureStepper(name: heater.name, value: warmTo, range: heater.range, step: heater.step) {
                        store.setTemperature(of: heater.id, warmTo: $0)
                    }
                } else if heater.canSwitch {
                    Toggle("\(heater.name) heat", isOn: Binding { setting.mode != .off } set: { store.setMode($0 ? .heat : .off, of: heater) })
                        .labelsHidden()
                }
            }
        }
    }
}

/// What a room's speaker plays. Nothing without a song.
struct SongBar: View {
    let speaker: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        let leader = store.house?.leader(of: speaker) ?? speaker
        if speaker.state != .unreachable, let title = leader.title {
            ControlBar(symbol: "music.note", name: title, detail: leader.artist) { pause(leader) }
        }
    }

    private func pause(_ leader: MediaPlayer) -> some View {
        let isPlaying = leader.state == .playing
        return Button { store.set(.playing(!isPlaying), on: leader) } label: {
            Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .background(.button, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .contentTransition(.symbolEffect(.replace))
        .sensoryFeedback(.impact, trigger: isPlaying)
    }
}

/// How far the car can go, and how full it is when there is room for that. It opens the car's page.
struct CarTile: View {
    let car: Car
    let isWide: Bool

    var body: some View {
        ControlBar(
            symbol: car.symbol, name: car.title, detail: car.troubleText?.capitalizedFirst ?? (isWide ? nil : car.rangeText),
            needsYou: car.trouble != nil, page: .car
        ) {
            if isWide, let battery = car.battery {
                HStack(spacing: 8) {
                    if let range = car.rangeText { Text(range).font(.footnote).foregroundStyle(.secondary) }
                    Image(systemName: "battery.\(Int((battery * 4).rounded()) * 25)percent")
                        .font(.title3)
                        .accessibilityLabel(car.percent(battery))
                }
            }
        }
    }
}
