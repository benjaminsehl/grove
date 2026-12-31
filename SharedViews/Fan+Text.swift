import Foundation

extension Fan {
    /// Off, Offline, or how it is running, such as "60%", "Auto" or "Night, 20%".
    var status: String {
        switch state {
        case .off: return "Off"
        case .unreachable: return "Offline"
        case .on:
            // "Normal" only means that nothing special is on.
            let mode = preset?.lowercased() == "normal" ? nil : preset?.capitalized
            let parts = [mode, speed?.percent].compactMap(\.self)
            return parts.isEmpty ? "On" : parts.joined(separator: ", ")
        }
    }

    /// What goes beside the speed slider, which has no level to show while the fan picks its own speed.
    var speedText: String {
        guard isOn else { return status }
        return speed?.percent ?? preset.map { "Set by \($0.capitalized)" } ?? status
    }

    /// How clean the air is, by the bands of the US air quality index.
    var air: String? {
        dust.map { dust in
            let quality = dust <= 9 ? "Clean" : dust <= 35 ? "Fair" : "Poor"
            return "\(quality), PM2.5 is \(dust.formatted(.number.precision(.fractionLength(0))))"
        }
    }
}

extension Double {
    /// A share such as 60%.
    var percent: String { formatted(.percent.precision(.fractionLength(0))) }
}
