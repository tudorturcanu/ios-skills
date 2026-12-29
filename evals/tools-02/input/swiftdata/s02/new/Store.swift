import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let schema = Schema([Album.self, Photo.self, Place.self])
    return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
}
