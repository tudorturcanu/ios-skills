import Foundation
import SwiftData

@Model
final class Album {
    @Attribute(originalName: "title") var name: String
    var createdAt: Date
    @Relationship(inverse: \Photo.albums) var photos: [Photo] = []

    init(name: String, createdAt: Date) {
        self.name = name
        self.createdAt = createdAt
    }
}

@Model
final class Photo {
    var fileName: String
    var caption: String = ""
    @Attribute(originalName: "stars") var rating: Double
    @Relationship(originalName: "album") var albums: [Album] = []
    @Relationship(originalName: "place") var location: Place?

    init(fileName: String, caption: String = "", rating: Double = 0) {
        self.fileName = fileName
        self.caption = caption
        self.rating = rating
    }
}

@Model
final class Place {
    var name: String
    var latitude: Double
    var longitude: Double
    @Relationship(inverse: \Photo.location) var photos: [Photo] = []

    init(name: String, latitude: Double, longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
}
