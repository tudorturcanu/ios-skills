import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Gathering.self, Guest.self, Chore.self, configurations: ModelConfiguration(url: url))
}
