import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Item.self, configurations: ModelConfiguration(url: url))
}
