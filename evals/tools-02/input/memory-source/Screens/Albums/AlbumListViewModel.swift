import Foundation

@MainActor
final class AlbumListViewModel {
    private let library: PhotoLibrary

    init(library: PhotoLibrary) {
        self.library = library
    }

    var albums: [Album] {
        library.albums
    }
}
