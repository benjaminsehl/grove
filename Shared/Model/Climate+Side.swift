/// In auto there are two temperatures to choose from. The other modes use one of them.
extension ClimateSetting {
    enum Side: Sendable {
        case warm, cool
    }

    /// The side its mode uses. Auto uses both, so there the preferred one counts. Nil when it is off.
    func side(preferring side: Side) -> Side? {
        switch mode {
        case .auto: side
        case .heat: .warm
        case .cool: .cool
        case .off: nil
        }
    }

    func temperature(_ side: Side) -> Double? {
        side == .warm ? warmTo : coolTo
    }
}

extension Climate {
    /// What one side can be set to. In auto, the warm temperature stays below the cool one.
    func range(of side: ClimateSetting.Side) -> ClosedRange<Double> {
        guard let setting, setting.mode == .auto, let warmTo = setting.warmTo, let coolTo = setting.coolTo else { return range }
        let gap = ClimateSetting.smallestGap
        return switch side {
        case .warm: range.lowerBound...min(max(coolTo - gap, range.lowerBound), range.upperBound)
        case .cool: max(min(warmTo + gap, range.upperBound), range.lowerBound)...range.upperBound
        }
    }
}
