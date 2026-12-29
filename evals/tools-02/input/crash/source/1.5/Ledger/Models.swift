import Foundation
import LedgerKit

enum TransactionKind: String, Codable {
    case expense
    case income
    case refund

    init(code: String) {
        switch code.uppercased() {
        case "D", "DEBIT":
            self = .expense
        case "C", "CREDIT":
            self = .income
        case "R":
            self = .refund
        default:
            fatalError("Unsupported entry code \(code)")
        }
    }
}

struct Transaction: Codable, Identifiable, Equatable {
    var id: Int
    var date: Date
    var payee: String
    var memo: String
    var reference: String
    var amount: Money
    var kind: TransactionKind
    var categoryID: Int
    var archived: Bool = false

    var displayPayee: String {
        payee.trimmingCharacters(in: .whitespaces)
    }

    var signedMinorUnits: Int {
        kind == .expense ? -amount.minorUnits : amount.minorUnits
    }
}

struct Category: Codable, Identifiable, Equatable {
    var id: Int
    var name: String
    var parentID: Int?
}

struct Account: Codable, Identifiable {
    var id: Int
    var name: String
    var balance: Money
}

struct Envelope: Codable, Identifiable {
    var id: Int
    var name: String
    var allotted: Money
    var selected: Bool
}

struct LedgerDocument: Codable {
    var homeCurrency: CurrencyCode
    var accounts: [Account]
    var categories: [Category]
    var transactions: [Transaction]
    var envelopes: [Envelope]
}
