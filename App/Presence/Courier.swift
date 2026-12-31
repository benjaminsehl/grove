import Foundation

/// Leaves news for the house with iOS, which sends it once there is a way, also while the app is closed.
@MainActor
final class Courier: NSObject {
    private static let name = "grove.whereabouts"
    /// How long iOS keeps trying, in seconds. Later, only the phone itself can say whether it's still true.
    private static let patience: TimeInterval = 60 * 60

    /// Called when the house has heard something.
    private let onHeard: @MainActor (Whereabouts) -> Void
    /// The tasks that got an answer with something in it.
    private var answered: Set<Int> = []
    private lazy var session = makeSession()

    init(onHeard: @escaping @MainActor (Whereabouts) -> Void) {
        self.onHeard = onHeard
    }

    /// Hears what became of the news that iOS sent while the app was closed.
    func start() {
        _ = session
    }

    /// Takes the news to every address, because the phone may be home or not by then. Hearing it twice is harmless.
    func take(_ news: Whereabouts, to addresses: [URL]) throws {
        // iOS only sends files while the app is closed.
        let file = URL.cachesDirectory.appending(path: "whereabouts.json")
        try JSONEncoder().encode(news.message).write(to: file)
        let note = try String(decoding: JSONEncoder().encode(news), as: UTF8.self)
        for address in addresses {
            var request = URLRequest(url: address)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let task = session.uploadTask(with: request, fromFile: file)
            task.taskDescription = note
            task.resume()
        }
    }

    /// Stops what is still on its way, so that old news can't arrive after newer.
    func recall() async {
        for task in await session.allTasks { task.cancel() }
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.name)
        configuration.timeoutIntervalForResource = Self.patience
        return URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
    }

    private func finish(_ task: URLSessionTask, isSent: Bool) {
        // A webhook that nothing listens to answers as well, but with nothing in it.
        let isAnswered = answered.remove(task.taskIdentifier) != nil
        guard isSent, isAnswered, (task.response as? HTTPURLResponse)?.statusCode == 200,
              let note = task.taskDescription, let news = try? JSONDecoder().decode(Whereabouts.self, from: Data(note.utf8))
        else { return }
        onHeard(news)
    }
}

/// The session calls these on the main thread, as it was asked to.
extension Courier: URLSessionDataDelegate {
    nonisolated func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let id = dataTask.taskIdentifier
        MainActor.assumeIsolated { _ = answered.insert(id) }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let isSent = error == nil
        MainActor.assumeIsolated { finish(task, isSent: isSent) }
    }
}
