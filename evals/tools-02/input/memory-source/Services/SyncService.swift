import Foundation

enum SyncState: Equatable {
    case idle
    case syncing(Double)
    case upToDate(Date)

    var label: String {
        switch self {
        case .idle: return "Waiting to sync"
        case .syncing(let progress): return "Syncing \(Int(progress * 100))%"
        case .upToDate: return "Up to date"
        }
    }
}

@MainActor
final class SyncService {
    private var listeners: [UUID: AsyncStream<SyncState>.Continuation] = [:]
    private(set) var state: SyncState = .idle

    func updates() -> AsyncStream<SyncState> {
        AsyncStream { continuation in
            let key = UUID()
            listeners[key] = continuation
            continuation.yield(state)
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    self?.listeners[key] = nil
                }
            }
        }
    }

    func publish(_ newState: SyncState) {
        state = newState
        for listener in listeners.values {
            listener.yield(newState)
        }
    }
}
