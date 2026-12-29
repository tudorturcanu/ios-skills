import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Customer.self, Order.self, configurations: ModelConfiguration(url: url))
}
