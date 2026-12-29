import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Playlist.self, Track.self, Artist.self, configurations: ModelConfiguration(url: url))
}
