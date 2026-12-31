import Testing
@testable import Home

struct ClimateSideTests {
    private func heater(_ setting: ClimateSetting) -> Climate {
        Climate(id: "heat", name: "Heat", kind: .thermostat, range: 5...30, setting: setting)
    }

    @Test func eachModeTurnsItsOwnTemperature() {
        #expect(ClimateSetting(mode: .heat).side(preferring: .cool) == .warm)
        #expect(ClimateSetting(mode: .cool).side(preferring: .warm) == .cool)
        #expect(ClimateSetting(mode: .auto).side(preferring: .cool) == .cool)
        #expect(ClimateSetting(mode: .off).side(preferring: .warm) == nil)
    }

    @Test func autoKeepsTheTwoTemperaturesApart() {
        let auto = heater(ClimateSetting(mode: .auto, warmTo: 20, coolTo: 26))
        #expect(auto.range(of: .warm) == 5...24)
        #expect(auto.range(of: .cool) == 22...30)
    }

    @Test func aTemperatureAtTheEdgeLeavesOneChoice() {
        let auto = heater(ClimateSetting(mode: .auto, warmTo: 30, coolTo: 5))
        #expect(auto.range(of: .warm) == 5...5)
        #expect(auto.range(of: .cool) == 30...30)
    }

    @Test func otherModesUseTheWholeRange() {
        #expect(heater(ClimateSetting(mode: .heat, warmTo: 20, coolTo: 21)).range(of: .warm) == 5...30)
    }
}
