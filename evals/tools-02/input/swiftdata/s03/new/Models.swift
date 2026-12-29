import Foundation
import SwiftData

enum LedgerSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Account.self, Expense.self] }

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
}

enum LedgerSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Account.self, Expense.self] }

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
        var amountMinorUnits: Int = 0
        var spentAt: Date
        var memo: String?
        var account: Account?

        init(merchant: String, amountMinorUnits: Int, spentAt: Date, memo: String? = nil) {
            self.merchant = merchant
            self.amountMinorUnits = amountMinorUnits
            self.spentAt = spentAt
            self.memo = memo
        }
    }
}

typealias Account = LedgerSchemaV2.Account
typealias Expense = LedgerSchemaV2.Expense

enum LedgerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LedgerSchemaV1.self, LedgerSchemaV2.self] }
    static var stages: [MigrationStage] { [toMinorUnits] }

    nonisolated(unsafe) private static var pending: [PersistentIdentifier: Int] = [:]

    static let toMinorUnits = MigrationStage.custom(
        fromVersion: LedgerSchemaV1.self,
        toVersion: LedgerSchemaV2.self,
        willMigrate: { context in
            let expenses = try context.fetch(FetchDescriptor<LedgerSchemaV1.Expense>())
            for expense in expenses {
                pending[expense.persistentModelID] = Int((expense.amount * 100).rounded())
            }
        },
        didMigrate: { context in
            let expenses = try context.fetch(FetchDescriptor<LedgerSchemaV2.Expense>())
            for expense in expenses {
                if let value = pending[expense.persistentModelID] {
                    expense.amountMinorUnits = value
                }
            }
            try context.save()
            pending = [:]
        }
    )
}
