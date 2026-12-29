import UIKit

final class PhotoLibrary {
    private(set) var albums: [Album] = []
    private var photos: [Int: [Photo]] = [:]

    init() {
        load()
    }

    func photos(inAlbum id: Int) -> [Photo] {
        photos[id] ?? []
    }

    var allPhotos: [Photo] {
        photos.keys.sorted().flatMap { photos[$0] ?? [] }
    }

    private func load() {
        let names = ["Coastline", "City nights", "Trail days", "Kitchen"]
        let places = ["Old Harbor", "Station Square", "Ridge Path", "Home"]
        let cameras = ["X100", "Pocket 7", "Alpha 6", "Phone"]
        let subjects = ["Harbor", "Lantern", "Summit", "Bread", "Pier", "Window", "Creek", "Citrus",
                        "Gull", "Tram", "Pines", "Table"]
        var nextID = 1
        for (albumIndex, name) in names.enumerated() {
            var items: [Photo] = []
            for offset in 0..<12 {
                let subject = subjects[(offset + albumIndex * 3) % subjects.count]
                let photo = Photo(id: nextID,
                                  albumID: albumIndex,
                                  title: "\(subject) \(offset + 1)",
                                  location: places[albumIndex],
                                  camera: cameras[(offset + albumIndex) % cameras.count],
                                  takenAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(nextID) * 86_400),
                                  hue: CGFloat((nextID * 29) % 360) / 360,
                                  tags: [subject.lowercased(), name.lowercased()])
                items.append(photo)
                nextID += 1
            }
            photos[albumIndex] = items
            albums.append(Album(id: albumIndex,
                                name: name,
                                summary: places[albumIndex],
                                photoCount: items.count))
        }
    }
}
