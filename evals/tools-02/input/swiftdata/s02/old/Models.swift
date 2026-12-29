import Foundation
import SwiftData

@Model
final class Album {
    var title: String
    var createdAt: Date
    @Relationship(inverse: \Photo.album) var photos: [Photo] = []

    init(title: String, createdAt: Date) {
        self.title = title
        self.createdAt = createdAt
    }
}

@Model
final class Photo {
    var fileName: String
    var caption: String?
    var stars: Int
    var album: Album?
    var place: Place?

    init(fileName: String, caption: String? = nil, stars: Int = 0) {
        self.fileName = fileName
        self.caption = caption
        self.stars = stars
    }
}

@Model
final class Place {
    var name: String
    var latitude: Double
    var longitude: Double
    @Relationship(inverse: \Photo.place) var photos: [Photo] = []

    init(name: String, latitude: Double, longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
}
