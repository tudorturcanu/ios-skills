import Foundation

final class SearchIndex {
    private let library: PhotoLibrary
    private lazy var terms: [(Photo, String)] = library.allPhotos.map { photo in
        let text = ([photo.title, photo.location, photo.camera] + photo.tags).joined(separator: " ")
        return (photo, text.lowercased())
    }

    init(library: PhotoLibrary) {
        self.library = library
    }

    func matches(_ query: String) -> [Photo] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return terms.filter { $0.1.contains(needle) }.map(\.0)
    }
}
