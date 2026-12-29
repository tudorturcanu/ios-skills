import Foundation
import LedgerKit

struct BreakdownLine {
    let title: String
    let amount: Money
}

struct ReportBuilder {
    let store: LedgerStore

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    func topPayees(limit: Int = 5) -> [BreakdownLine] {
        var sums: [String: Int] = [:]
        for transaction in store.transactions where transaction.kind == .expense {
            let converted = store.rates.convert(transaction.amount, to: store.homeCurrency)
            sums[transaction.displayPayee, default: 0] += converted.minorUnits
        }
        return sums
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { BreakdownLine(title: $0.key, amount: Money(minorUnits: $0.value, currency: store.homeCurrency)) }
    }

    func categoryBreakdown() -> [BreakdownLine] {
        var sums: [Int: Int] = [:]
        for transaction in store.transactions where transaction.kind == .expense {
            let converted = store.rates.convert(transaction.amount, to: store.homeCurrency)
            sums[transaction.categoryID, default: 0] += converted.minorUnits
        }
        return sums
            .sorted { $0.value > $1.value }
            .map { entry in
                let title = store.category(id: entry.key)?.name ?? "Uncategorized"
                return BreakdownLine(
                    title: title,
                    amount: Money(minorUnits: entry.value, currency: store.homeCurrency)
                )
            }
    }

    func monthlyTrend(year: Int) -> [BreakdownLine] {
        var buckets = [Int](repeating: 0, count: 12)
        for transaction in store.transactions {
            let parts = calendar.dateComponents([.year, .month], from: transaction.date)
            guard parts.year == year, let month = parts.month else { continue }
            add(transaction, to: &buckets, month: month)
        }
        let symbols = calendar.shortMonthSymbols
        return buckets.enumerated().map { index, value in
            BreakdownLine(title: symbols[index], amount: Money(minorUnits: value, currency: store.homeCurrency))
        }
    }

    private func add(_ transaction: Transaction, to buckets: inout [Int], month: Int) {
        guard transaction.kind == .expense else { return }
        let converted = store.rates.convert(transaction.amount, to: store.homeCurrency)
        buckets[month] += converted.minorUnits
    }

    func summary() -> [BreakdownLine] {
        let expenses = store.transactions
            .filter { $0.kind == .expense }
            .map { store.rates.convert($0.amount, to: store.homeCurrency) }
        let statistics = Statistics(expenses)
        let currency = store.homeCurrency
        return [
            BreakdownLine(title: "Net worth", amount: store.netWorth()),
            BreakdownLine(title: "Spent", amount: Money(minorUnits: statistics.total, currency: currency)),
            BreakdownLine(title: "Average", amount: Money(minorUnits: statistics.mean, currency: currency)),
            BreakdownLine(title: "Median", amount: Money(minorUnits: statistics.median, currency: currency)),
            BreakdownLine(title: "Largest", amount: Money(minorUnits: statistics.largest, currency: currency)),
        ]
    }
}
