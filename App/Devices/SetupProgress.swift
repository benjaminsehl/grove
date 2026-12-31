import Observation

/// Takes someone through a setup, one step at a time.
@MainActor
@Observable
final class SetupProgress {
    private(set) var step: SetupStep?
    private(set) var isWorking = false
    private(set) var problem: String?
    var answers = SetupAnswers()

    private let start: SetupStart
    private let service: any DeviceService

    init(_ start: SetupStart, service: any DeviceService) {
        self.start = start
        self.service = service
    }

    func begin() async {
        guard step == nil else { return }
        await work { try await $0.begin(self.start) }
    }

    func send() async {
        guard let step, case .form(let form) = step.content else { return }
        await send(answers.message(for: form.fields), to: step)
    }

    func choose(_ choice: SetupStep.Choice) async {
        guard let step else { return }
        await send(["next_step_id": .string(choice.id)], to: step)
    }

    func send(_ code: HomeKitCode) async {
        guard let step else { return }
        await send(["pairing_code": .string(code.dashed)], to: step)
        // After a failed try, Home Assistant may take the next code only as a sign to start over.
        if problem == nil, let now = self.step, now.isHomeKitCode, now.form?.problems.isEmpty == true {
            await send(["pairing_code": .string(code.dashed)], to: now)
        }
    }

    /// Looks again while Home Assistant is busy, or someone signs in on a web page.
    func keepUp() async {
        while !Task.isCancelled, let step, step.goesOnByItself {
            guard (try? await Task.sleep(for: .seconds(1.5))) != nil else { return }
            guard let latest = try? await service.latest(of: step), !Task.isCancelled else { continue }
            show(latest)
        }
    }

    /// What the setup added. Nil when it isn't one thing that someone would name, such as a bridge with its lamps.
    func added() async -> HomeDevice? {
        guard case .done(let entry?) = step?.content else { return nil }
        let devices = (try? await service.devices(addedAs: entry)) ?? []
        return devices.count == 1 ? devices[0] : devices.first { $0.camera != nil }
    }

    /// Leaves nothing half done in Home Assistant.
    func cancel() {
        guard start.isOurs, let step, !step.isOver else { return }
        Task { [service] in await service.cancel(step) }
    }

    private func send(_ values: [String: JSONValue], to step: SetupStep) async {
        await work { try await $0.answer(step, with: values) }
    }

    private func work(_ work: (any DeviceService) async throws -> SetupStep) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        problem = nil
        do {
            show(try await work(service))
        } catch {
            problem = error.localizedDescription
        }
    }

    private func show(_ next: SetupStep) {
        // The same form again has something wrong in it, so what was filled in stays.
        if let form = next.form, form.name != step?.form?.name { answers = SetupAnswers(form.fields) }
        // Each look at a web step makes a new address for the same page.
        if case .web = next.content, case .web = step?.content { return }
        step = next
        if case .addAgain = start, case .known = next.content { step?.content = .done(entry: nil) }
    }
}
