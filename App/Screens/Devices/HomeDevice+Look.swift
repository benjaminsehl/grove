import SwiftUI

extension HomeDevice.Kind {
    var symbol: String {
        switch self {
        case .light: "lightbulb.fill"
        case .fan: "fan.fill"
        case .climate: "thermometer.medium"
        case .tv: "tv.fill"
        case .speaker: "hifispeaker.fill"
        case .projector: "videoprojector.fill"
        case .camera: "web.camera.fill"
        case .lock: "lock.fill"
        // Neither open nor closed: a garage opener without a sensor can't know.
        case .cover: "arrow.up.and.down"
        case .appliance: "dishwasher.fill"
        case .sensor: "sensor.fill"
        case .other: "powerplug.fill"
        }
    }
}

extension HomeDevice.Trouble {
    var text: String {
        switch self {
        case .signIn: "Sign in again"
        case .offline: "Offline"
        case .battery(let level?): "Battery \(level)%"
        case .battery(nil): "Low battery"
        }
    }
}
