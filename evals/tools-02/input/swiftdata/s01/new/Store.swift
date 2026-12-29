import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let configuration = ModelConfiguration(url: url)
    return try ModelContainer(for: Workout.self, configurations: configuration)
}
