import CoreLocation
import Observation
import UIKit

/// Tells the house when this iPhone leaves and comes home, so it knows when everyone is out. iOS wakes the app for it.
@MainActor
@Observable
final class Presence: NSObject {
    /// What iOS still needs from the person.
    enum Need {
        case always, precise
    }

    private static let region = "home"
    /// How long to wait between tries, in seconds. iOS gives the app about 30 in the background, and then takes over.
    private static let waits = [2]

    /// How the phone tells the house, once it is turned on.
    private(set) var record: PhoneRecord? {
        didSet { record?.save() }
    }
    /// Whose phone it is, while it is being turned on.
    private(set) var newOwner: PhoneTracker.Person?
    private(set) var need: Need?
    private(set) var problem: String?

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let keychain = ServerKeychain()
    @ObservationIgnored private lazy var courier = Courier { [weak self] in self?.houseHeard($0) }
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var isTelling = false
    @ObservationIgnored private var isRegistering = false

    /// Made at launch, because iOS starts the app in the background to say that the phone left or came home.
    override init() {
        record = PhoneRecord.load()
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        guard record != nil else { return }
        courier.start()
        watch()
    }

    static var isPossible: Bool {
        UIDevice.current.userInterfaceIdiom == .phone && CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
    }

    func people() async throws -> [PhoneTracker.Person] {
        guard let tracker else { return [] }
        return try await tracker.people()
    }

    func turnOn(for person: PhoneTracker.Person) {
        problem = nil
        newOwner = person
        proceed()
    }

    func cancel() {
        newOwner = nil
        need = nil
    }

    /// Stops telling the house, and lets it go by what it used before.
    /// - Parameter anyway: Stops even when Home Assistant can't be told, which leaves the person where they were last.
    func turnOff(anyway: Bool = false) async {
        guard let record else { return }
        do {
            try await tracker?.remove(record)
        } catch {
            problem = "Home Assistant didn’t hear that. \(error.localizedDescription)"
            guard anyway else { return }
        }
        stopWatching()
        await courier.recall()
        self.record = nil
        PhoneRecord.delete()
        problem = nil
    }

    /// Checks again where the phone is and tells what the house missed, when the app comes on screen.
    func catchUp() {
        guard record != nil else { return }
        updateNeed()
        watch()
        // What the house missed waits for where the phone is now.
        if record?.untold == nil { Task { await tellHouse() } }
    }

    private var tracker: PhoneTracker? { keychain.load().map(PhoneTracker.init) }

    /// Asks for whatever permission is missing, and registers the phone once it has them all.
    private func proceed() {
        updateNeed()
        guard let newOwner else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        // iOS shows this question once. After that, only Settings can change the answer.
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        case .authorizedAlways where need == nil: Task { await register(for: newOwner) }
        default: break
        }
    }

    private func updateNeed() {
        need = switch manager.authorizationStatus {
        case .notDetermined: nil
        case .authorizedAlways: manager.accuracyAuthorization == .fullAccuracy ? nil : .precise
        default: .always
        }
    }

    private func register(for person: PhoneTracker.Person) async {
        guard !isRegistering, let tracker else { return }
        isRegistering = true
        defer { isRegistering = false }
        do {
            record = try await tracker.register(.current, for: person)
            watch()
        } catch {
            problem = error.localizedDescription
        }
        newOwner = nil
    }

    private func watch() {
        guard let zone = record?.zone else { return }
        let center = CLLocationCoordinate2D(latitude: zone.center.latitude, longitude: zone.center.longitude)
        let home = CLCircularRegion(center: center, radius: zone.radius, identifier: Self.region)
        manager.startMonitoring(for: home)
        // Uses the cell towers, so it costs little power.
        manager.startMonitoringSignificantLocationChanges()
        manager.requestState(for: home)
        if record?.isHome == nil || record?.untold != nil { manager.requestLocation() }
    }

    private func stopWatching() {
        for region in manager.monitoredRegions where region.identifier == Self.region { manager.stopMonitoring(for: region) }
        manager.stopMonitoringSignificantLocationChanges()
    }

    /// - Parameter isHome: Whether the phone is home, or nil to go by the spot.
    private func notice(isHome: Bool?, at location: CLLocation?) {
        guard let record else { return }
        let spot = location.flatMap(Spot.init)
        // A vague spot, such as from a cell tower, doesn't change whether the phone is home.
        let seen = isHome ?? spot.flatMap(record.zone.contains)
        guard let isHome = seen ?? record.isHome else { return }
        let now = Whereabouts(isHome: isHome, spot: spot, zone: record.zone)
        guard self.record?.note(now, isSure: seen != nil) == true else { return }
        Task { await tellHouse() }
    }

    /// Tells the house what it hasn't heard. What still fails is left to iOS, which sends it once there is a way.
    private func tellHouse() async {
        guard !isTelling, let tracker, record != nil else { return }
        isTelling = true
        stayAwake()
        defer {
            isTelling = false
            rest()
        }
        await courier.recall()
        var waits = Self.waits[...]
        while let record, record.untold != nil || (record.told != nil && !record.isInUse) {
            do {
                try await tell(record, through: tracker)
                problem = nil
            } catch {
                // Nothing is lost if the house doesn't hear it again.
                guard !record.isRepeat else {
                    if self.record?.untold == record.untold { self.record?.untold = nil }
                    continue
                }
                problem = "The house hasn’t heard the latest from this iPhone. \(error.localizedDescription)"
                guard let wait = waits.popFirst() else { return leaveToIOS(through: tracker) }
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    private func tell(_ record: PhoneRecord, through tracker: PhoneTracker) async throws {
        if let news = record.untold {
            try await tracker.tell(news, through: record.webhook)
            guard self.record?.webhook == record.webhook else { return }
            self.record?.heard(news)
        } else {
            try await tracker.putInUse(record)
            if self.record?.webhook == record.webhook { self.record?.isInUse = true }
        }
    }

    private func leaveToIOS(through tracker: PhoneTracker) {
        guard let record, let news = record.untold else { return }
        try? courier.take(news, to: tracker.doors(for: record.webhook))
    }

    private func houseHeard(_ news: Whereabouts) {
        record?.heard(news)
        // Something newer may be waiting by now.
        guard record?.untold == nil else { return }
        problem = nil
        Task { await tellHouse() }
    }

    /// Without this, iOS could pause the app before the house has heard.
    private func stayAwake() {
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.rest() }
        }
    }

    private func rest() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}

/// iOS calls these on the main thread, where the manager was made.
extension Presence: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated { proceed() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        guard state != .unknown else { return }
        let location = manager.location
        MainActor.assumeIsolated { notice(isHome: state == .inside, at: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { notice(isHome: nil, at: locations.last) }
    }

    /// iOS keeps trying by itself.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}

private extension Spot {
    /// A place the phone was in the last few minutes.
    init?(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0, location.timestamp.timeIntervalSinceNow > -300 else { return nil }
        self.init(
            latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, accuracy: location.horizontalAccuracy
        )
    }
}

extension PhoneTracker.Phone {
    @MainActor static var current: Self {
        let device = UIDevice.current
        return Self(
            id: device.identifierForVendor?.uuidString ?? UUID().uuidString, model: device.model, system: device.systemVersion,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1"
        )
    }
}
