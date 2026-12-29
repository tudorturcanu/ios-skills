import Foundation
import LedgerKit

struct ImportResult {
    var added = 0
    var skipped = 0
}

struct ImportService {
    let store: LedgerStore

    private static let dateParser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    @discardableResult
    func importStatement(at url: URL) -> ImportResult {
        var result = ImportResult()
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return result }
        for row in CSVReader().rows(in: text) {
            if let transaction = parse(row), !isDuplicate(transaction) {
                store.add(transaction)
                result.added += 1
            } else {
                result.skipped += 1
            }
        }
        return result
    }

    private func isDuplicate(_ candidate: Transaction) -> Bool {
        guard !candidate.reference.isEmpty else { return false }
        return store.transactions.contains {
            $0.reference == candidate.reference && $0.date == candidate.date
        }
    }

    private func parse(_ row: CSVRow) -> Transaction? {
        guard let date = Self.dateParser.date(from: row[0]),
              let value = Int(row[3]) else { return nil }
        let kind = TransactionKind(code: row[2])
        return Transaction(
            id: store.nextTransactionID,
            date: date,
            payee: row[1],
            memo: row[4],
            reference: row[5],
            amount: Money(minorUnits: value, currency: store.homeCurrency),
            kind: kind,
            categoryID: Int(row[6]) ?? 1
        )
    }
}
