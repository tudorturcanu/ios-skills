import Foundation
import SwiftData

struct DeliveryAddress: Codable {
    var street: String
    var city: String
    var postalCode: String
    var countryCode: String = "CH"
}

@Model
final class Customer {
    var name: String
    var phone: String?
    var address: DeliveryAddress
    @Relationship(deleteRule: .cascade, inverse: \Order.customer) var orders: [Order] = []

    init(name: String, phone: String? = nil, address: DeliveryAddress) {
        self.name = name
        self.phone = phone
        self.address = address
    }
}

@Model
final class Order {
    var reference: String
    var placedAt: Date
    var totalCents: Int
    var note: String?
    var customer: Customer?

    init(reference: String, placedAt: Date, totalCents: Int) {
        self.reference = reference
        self.placedAt = placedAt
        self.totalCents = totalCents
    }
}
