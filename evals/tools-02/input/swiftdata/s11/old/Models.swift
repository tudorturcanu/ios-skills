import Foundation
import SwiftData

@Model
final class Item {
    var name: String
    var serialNumber: String?
    var purchasePrice: Double
    var receiptImage: Data?
    var warrantyUntil: Date?
    var tags: [Tag] = []
    var location: StorageLocation?

    init(name: String, serialNumber: String? = nil, purchasePrice: Double, receiptImage: Data? = nil) {
        self.name = name
        self.serialNumber = serialNumber
        self.purchasePrice = purchasePrice
        self.receiptImage = receiptImage
    }
}

@Model
final class Tag {
    var title: String

    init(title: String) {
        self.title = title
    }
}

@Model
final class StorageLocation {
    @Attribute(.unique) var code: String
    var summary: String?
    @Relationship(deleteRule: .nullify, inverse: \Item.location) var items: [Item] = []

    init(code: String, summary: String? = nil) {
        self.code = code
        self.summary = summary
    }
}
