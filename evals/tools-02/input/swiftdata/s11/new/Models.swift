import Foundation
import SwiftData

@Model
final class Item {
    var name: String
    var serialNumber: String?
    var purchasePrice: Double
    var receiptImage: Data?
    var warrantyUntil: Date?
    @Relationship(inverse: \Tag.items) var tags: [Tag] = []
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
    var items: [Item] = []

    init(title: String) {
        self.title = title
    }
}

@Model
final class StorageLocation {
    var code: String
    var summary: String = ""
    @Relationship(deleteRule: .cascade, inverse: \Item.location) var items: [Item] = []

    init(code: String, summary: String = "") {
        self.code = code
        self.summary = summary
    }
}
