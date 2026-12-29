import Foundation
import SwiftData

@Model
final class Playlist {
    var name: String
    var createdAt: Date
    @Relationship(inverse: \Track.appearsIn) var entries: [Track] = []

    init(name: String, createdAt: Date) {
        self.name = name
        self.createdAt = createdAt
    }
}

@Model
final class Track {
    var title: String
    var seconds: Int
    var playCount: Int
    var artist: Artist?
    @Relationship(originalName: "playlists") var appearsIn: [Playlist] = []

    init(title: String, seconds: Int, playCount: Int = 0) {
        self.title = title
        self.seconds = seconds
        self.playCount = playCount
    }
}

@Model
final class Artist {
    var name: String
    var country: String?
    @Relationship(inverse: \Track.artist) var tracks: [Track] = []

    init(name: String, country: String? = nil) {
        self.name = name
        self.country = country
    }
}
