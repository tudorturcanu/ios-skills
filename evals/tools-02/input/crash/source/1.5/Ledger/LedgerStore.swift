import Foundation
import LedgerKit

final class LedgerStore {
    private(set) var document: LedgerDocument
    var rates = RateTable.standard
    var observers: [() -> Void] = []

    init(document: LedgerDocument) {
        self.document = document
    }

    static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func load() -> LedgerStore {
        let url = documentsDirectory.appendingPathComponent("ledger.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: url),
           let document = try? decoder.decode(LedgerDocument.self, from: data) {
            return LedgerStore(document: document)
        }
        return LedgerStore(document: LedgerDocument(
            homeCurrency: .usd,
            accounts: [Account(id: 1, name: "Checking", balance: Money(minorUnits: 0, currency: .usd))],
            categories: [Category(id: 1, name: "General", parentID: nil)],
            transactions: [],
            envelopes: []
        ))
    }

    var homeCurrency: CurrencyCode { document.homeCurrency }
    var transactions: [Transaction] { document.transactions }
    var categories: [Category] { document.categories }
    var accounts: [Account] { document.accounts }
    var envelopes: [Envelope] { document.envelopes }

    func transaction(id: Int) -> Transaction? {
        document.transactions.first { $0.id == id }
    }

    func category(id: Int) -> Category? {
        document.categories.first { $0.id == id }
    }

    var nextTransactionID: Int {
        (document.transactions.map(\.id).max() ?? 0) + 1
    }

    func add(_ transaction: Transaction) {
        document.transactions.append(transaction)
        notify()
    }

    func replace(_ transaction: Transaction) {
        guard let index = document.transactions.firstIndex(where: { $0.id == transaction.id }) else {
            add(transaction)
            return
        }
        document.transactions[index] = transaction
        notify()
    }

    func archive(id: Int) {
        guard let index = document.transactions.firstIndex(where: { $0.id == id }) else { return }
        document.transactions[index].archived = true
    }

    func restore(id: Int) {
        guard let index = document.transactions.firstIndex(where: { $0.id == id }) else { return }
        document.transactions[index].archived = false
        notify()
    }

    func count(inCategory id: Int) -> Int {
        document.transactions.filter { $0.categoryID == id }.count
    }

    func removeCategory(id: Int) {
        document.categories.removeAll { $0.id == id }
        notify()
    }

    func moveCategory(id: Int, under parentID: Int?) {
        guard let index = document.categories.firstIndex(where: { $0.id == id }) else { return }
        guard parentID != id else { return }
        document.categories[index].parentID = parentID
        notify()
    }

    func setEnvelopes(_ envelopes: [Envelope]) {
        document.envelopes = envelopes
        notify()
    }

    func netWorth() -> Money {
        var total = Money.zero(homeCurrency)
        for account in accounts {
            total = total + rates.convert(account.balance, to: homeCurrency)
        }
        return total
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(document) else { return }
        try? data.write(to: Self.documentsDirectory.appendingPathComponent("ledger.json"), options: .atomic)
    }

    private func notify() {
        observers.forEach { $0() }
    }
}
