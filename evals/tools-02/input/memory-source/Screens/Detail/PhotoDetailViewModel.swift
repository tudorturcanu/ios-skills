import UIKit

@MainActor
final class PhotoDetailViewModel {
    let photo: Photo
    var onImage: ((UIImage) -> Void)?

    private let favorites: FavoritesStore
    private let usage: UsageRecorder
    private let images: ImagePipeline
    private var session: ViewingSession?
    private var loadTask: Task<Void, Never>?

    init(photo: Photo, favorites: FavoritesStore, usage: UsageRecorder, images: ImagePipeline) {
        self.photo = photo
        self.favorites = favorites
        self.usage = usage
        self.images = images
    }

    var isFavorite: Bool {
        favorites.contains(photo.id)
    }

    var caption: String {
        let count = usage.viewCount(for: photo.id)
        return count > 1 ? "\(photo.subtitle) · viewed \(count) times" : photo.subtitle
    }

    func appear() {
        session = usage.begin(screen: "detail", photoID: photo.id)
        loadTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 60_000_000)
            guard !Task.isCancelled, let self else { return }
            self.onImage?(self.images.preview(for: self.photo))
        }
    }

    func disappear() {
        loadTask?.cancel()
        loadTask = nil
        if let session {
            usage.end(session)
        }
        session = nil
    }

    func toggleFavorite() {
        favorites.toggle(photo.id)
    }
}
