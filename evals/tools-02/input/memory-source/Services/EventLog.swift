import Foundation

final class LogEntry {
    let message: String
    let date = Date()

    init(message: String) {
        self.message = message
    }
}

final class EventLog {
    static let shared = EventLog()

    private var entries: [LogEntry] = []
    private let limit = 8
    private let lock = NSLock()

    private init() {}

    func record(_ message: String) {
        lock.lock()
        defer { lock.unlock() }
        entries.append(LogEntry(message: message))
        if entries.count > limit {
            entries.removeFirst(entries.count - limit)
        }
    }

    var recent: [String] {
        lock.lock()
        defer { lock.unlock() }
        return entries.map(\.message)
    }
}
