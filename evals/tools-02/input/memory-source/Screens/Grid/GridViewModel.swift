import Foundation
import Combine

@MainActor
final class GridViewModel {
    let album: Album

    @Published private(set) var photos: [Photo] = []
    @Published private(set) var favoriteIDs: Set<Int> = []
    @Published private(set) var headline = ""

    private let favorites: FavoritesStore
    private let prefetcher: Prefetcher
    private var prefetchID: UUID?

    init(album: Album, library: PhotoLibrary, favorites: FavoritesStore, prefetcher: Prefetcher) {
        self.album = album
        self.favorites = favorites
        self.prefetcher = prefetcher
        photos = library.photos(inAlbum: album.id)

        $photos
            .map { "\($0.count) photos" }
            .assign(to: &$headline)

        favorites.addObserver(self) { [weak self] identifiers in
            MainActor.assumeIsolated {
                self?.favoriteIDs = identifiers
            }
        }
    }

    func warmUp() {
        prefetchID = prefetcher.warm(photos)
    }

    func stop() {
        if let prefetchID {
            prefetcher.cancel(prefetchID)
        }
    }

    func toggleFavorite(at index: Int) {
        guard photos.indices.contains(index) else { return }
        favorites.toggle(photos[index].id)
    }
}
