import Foundation

/// The things a family does with the whole house. Home Assistant's ids say which scene is which, because names can change.
enum EverydayScene: String, CaseIterable, Sendable {
    /// `bedtime` is the grown-ups' own, and `kidsBedtime` the children's.
    case arrive, leave, bedtime, kidsBedtime, movie, workout, dinner, work

    /// The first one that a house has counts. A script can do more than a scene, so it comes before an older scene.
    var ids: [HouseScene.ID] {
        switch self {
        case .arrive: ["script.come_home", "scene.i_m_home"]
        case .leave: ["script.leave_home"]
        case .bedtime: ["script.go_to_bed", "scene.bedtime"]
        case .kidsBedtime: ["script.put_kids_to_bed"]
        case .movie: ["script.watch_a_movie"]
        case .workout: ["script.work_out", "scene.workout_mode"]
        case .dinner: ["script.have_dinner"]
        case .work: ["script.get_ready_for_work"]
        }
    }

    /// All of them, with the four that fit the time of day first. They change place only three times a day, so that a
    /// thumb can learn where they are.
    static func order(at date: Date, calendar: Calendar = .current) -> [EverydayScene] {
        switch calendar.component(.hour, from: date) {
        case 5..<12: [.work, .leave, .workout, .arrive, .dinner, .kidsBedtime, .movie, .bedtime]
        case 12..<16: [.leave, .arrive, .workout, .movie, .dinner, .kidsBedtime, .bedtime, .work]
        default: [.dinner, .kidsBedtime, .movie, .bedtime, .leave, .arrive, .workout, .work]
        }
    }
}

extension HouseScene {
    /// What this scene is for. The demo house uses the plain names as ids.
    var use: EverydayScene? {
        EverydayScene(rawValue: id) ?? EverydayScene.allCases.first { $0.ids.contains(id) }
    }
}

extension House {
    /// The scene with this id, or the one that took over from it. Widgets keep the id they were set up with.
    func scene(_ id: HouseScene.ID) -> HouseScene? {
        allScenes.first { $0.id == id } ?? HouseScene(id: id, name: "").use.flatMap { scene(for: $0) }
    }

    /// Arriving, leaving and going to bed, in that order, for the ones this house has. Home Assistant can keep them in a room.
    var everydayScenes: [HouseScene] {
        [.arrive, .leave, .bedtime].compactMap { scene(for: $0) }
    }

    /// Every one that this house has, with those for the time of day first.
    func everydayScenes(at date: Date) -> [HouseScene] {
        EverydayScene.order(at: date).compactMap { scene(for: $0) }
    }

    func scene(for use: EverydayScene) -> HouseScene? {
        ([use.rawValue] + use.ids).lazy.compactMap { id in allScenes.first { $0.id == id } }.first
    }
}
