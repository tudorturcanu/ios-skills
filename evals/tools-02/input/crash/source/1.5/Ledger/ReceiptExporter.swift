import Foundation
import LedgerKit

struct ReceiptExporter {
    let store: LedgerStore

    func receipt(for transaction: Transaction) -> String {
        var lines: [String] = []
        lines.append("RECEIPT \(batchCode(from: transaction.reference))")
        lines.append(transaction.payee.uppercased())
        lines.append(transaction.amount.formatted)
        let stamp = ISO8601DateFormatter()
        stamp.formatOptions = [.withFullDate]
        lines.append(stamp.string(from: transaction.date))
        if transaction.archived {
            lines.append("ARCHIVED")
        }
        if !transaction.memo.isEmpty {
            lines.append(transaction.memo)
        }
        if let category = store.category(id: transaction.categoryID) {
            lines.append(CategoryTree(store: store).path(for: category))
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Header fields
    private func batchCode(from reference: String) -> String {
        let text = reference as NSString
        return text.substring(with: NSRange(location: 0, length: 8))
    }

    func write(_ text: String, name: String) {
        let url = LedgerStore.documentsDirectory.appendingPathComponent(name)
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }
}
