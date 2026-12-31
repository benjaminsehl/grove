import Foundation

extension Car {
    var symbol: String { charging == .charging ? "bolt.car.fill" : "car.fill" }

    /// Its name, without the capitals that a car gives its own model.
    var title: String {
        name.split(separator: " ").map { word in
            word.count > 3 && word.allSatisfy(\.isUppercase) ? word.capitalized : String(word)
        }.joined(separator: " ")
    }

    /// Such as "356 km".
    var rangeText: String? { range.map { "\(Int($0.rounded())) km" } }

    /// Such as "62%, 356 km, not plugged in".
    func charge(at now: Date) -> String {
        guard let battery else { return "No news until it wakes up" }
        return [percent(battery), rangeText, plug(at: now)].compactMap(\.self).joined(separator: ", ")
    }

    /// Such as "Locked, climate on, 8° inside". A cabin cools down while the car sleeps, so its temperature is left out then.
    func condition(at now: Date) -> String? {
        guard battery != nil else { return nil }
        let facts = [
            openText,
            isLocked.map { $0 ? "locked" : "unlocked" },
            isClimateOn == true ? "climate on" : nil,
            asleepSince == nil ? inside.map { "\($0.degrees) inside" } : nil,
            asleepSince.map { "asleep since \($0.moment(at: now))" },
        ]
        let text = facts.compactMap(\.self).joined(separator: ", ")
        return text.isEmpty ? nil : text.prefix(1).uppercased() + text.dropFirst()
    }

    /// What to do something about, to follow the car's name, such as "window open".
    var troubleText: String? {
        switch trouble {
        case .open: openText
        case .noPower: "gets no power"
        case .low: "at \(percent(battery ?? 0)), not plugged in"
        case nil: nil
        }
    }

    private var openText: String? {
        openParts.isEmpty ? nil : "\(openParts.map(\.name).formatted(.list(type: .and))) open"
    }

    func plug(at now: Date) -> String? {
        switch charging {
        case .unplugged: "not plugged in"
        case .charging: fullAt.flatMap { $0 > now ? "full at \($0.formatted(date: .omitted, time: .shortened))" : nil } ?? "charging"
        case .full: "charged"
        case .waiting: "plugged in"
        case .noPower: "no power"
        case nil: nil
        }
    }

    /// The one thing worth adding to the charge on the car's own page, which shows the rest without words.
    func note(at now: Date, isWaking: Bool) -> String? {
        if isWaking { return "Waking up" }
        if openParts.contains(.door) { return "Door open" }
        if charging == .noPower { return "No power" }
        if let asleepSince { return "Asleep since \(asleepSince.moment(at: now))" }
        guard charging == .charging, let fullAt, fullAt > now else { return nil }
        return "Full at \(fullAt.formatted(date: .omitted, time: .shortened))"
    }

    /// Such as "Warming to 21°", or how warm it is when it does nothing.
    var cabin: String {
        guard isClimateOn == true, let target else {
            return asleepSince == nil ? inside.map { "\($0.degrees) inside" } ?? "Off" : "Off"
        }
        guard let inside, asleepSince == nil, abs(inside - target) > 1 else { return "Holding \(target.degrees)" }
        return "\(inside < target ? "Warming" : "Cooling") to \(target.degrees), \(inside.degrees) inside"
    }

    func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }
}

private extension Car.Part {
    var name: String {
        switch self {
        case .door: "door"
        case .window: "window"
        case .trunk: "trunk"
        case .frunk: "frunk"
        }
    }
}
