import Foundation
import SwiftData

@Model
final class Account {
    var name: String
    var currencyCode: String
    @Relationship(deleteRule: .cascade, inverse: \Expense.account) var expenses: [Expense] = []

    init(name: String, currencyCode: String) {
        self.name = name
        self.currencyCode = currencyCode
    }
}

@Model
final class Expense {
    var merchant: String
    var amount: Double
    var spentAt: Date
    var memo: String?
    var account: Account?

    init(merchant: String, amount: Double, spentAt: Date, memo: String? = nil) {
        self.merchant = merchant
        self.amount = amount
        self.spentAt = spentAt
        self.memo = memo
    }
}
