nonisolated extension Building {
    static let all = [home]

    static let home = Building(
        name: "Home",
        floors: [
            Floor(name: "Main floor", rooms: ["Living Room", "Hall", "Kitchen", "Laundry", "Study"]),
            Floor(name: "Upstairs", rooms: ["Library", "Bunk Room", "Landing", "Bedroom", "Bathroom", "Guest Room"]),
            Floor(name: "Basement", rooms: ["Theatre", "Gym", "Office"]),
        ],
        outside: ["Front", "Left side", "Right side", "Back", "Backyard"]
    )
}
