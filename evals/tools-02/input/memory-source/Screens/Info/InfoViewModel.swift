import Foundation

@MainActor
final class InfoViewModel {
    let photo: Photo
    var onStatus: ((String) -> Void)?

    private let sync: SyncService
    private var statusTask: Task<Void, Never>?

    init(photo: Photo, sync: SyncService) {
        self.photo = photo
        self.sync = sync
    }

    var rows: [(String, String)] {
        [("Title", photo.title),
         ("Location", photo.location),
         ("Camera", photo.camera),
         ("Taken", photo.subtitle)]
    }

    func startWatching() {
        statusTask = Task {
            for await state in sync.updates() {
                onStatus?(state.label)
            }
        }
    }

    deinit {
        statusTask?.cancel()
    }
}
