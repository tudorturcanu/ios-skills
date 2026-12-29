import Foundation

final class ViewingSession {
    let screen: String
    let photoID: Int
    let startedAt = Date()
    var endedAt: Date?

    init(screen: String, photoID: Int) {
        self.screen = screen
        self.photoID = photoID
    }

    var duration: TimeInterval {
        (endedAt ?? Date()).timeIntervalSince(startedAt)
    }
}

final class UsageRecorder {
    private var sessions: [ViewingSession] = []

    func begin(screen: String, photoID: Int) -> ViewingSession {
        let session = ViewingSession(screen: screen, photoID: photoID)
        sessions.append(session)
        return session
    }

    func end(_ session: ViewingSession) {
        session.endedAt = Date()
    }

    func totalTime(for photoID: Int) -> TimeInterval {
        sessions.filter { $0.photoID == photoID }.reduce(0) { $0 + $1.duration }
    }

    func viewCount(for photoID: Int) -> Int {
        sessions.filter { $0.photoID == photoID }.count
    }
}
