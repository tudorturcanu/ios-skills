import Foundation
import LedgerKit

struct Quote: Codable {
    var code: String
    var micros: Int
}

actor RatesService {
    private var lastRefresh: Date?

    var age: TimeInterval? {
        lastRefresh.map { Date().timeIntervalSince($0) }
    }

    func refresh(from url: URL, into table: RateTable) async -> RateTable {
        let quotes = await download(url)
        var updated = table
        let latest = index(quotes)
        for currency in CurrencyCode.allCases {
            if let micros = latest[currency.rawValue] {
                updated.update(currency, micros: micros)
            }
        }
        lastRefresh = Date()
        return updated
    }

    private func download(_ url: URL) async -> [Quote] {
        try? await Task.sleep(nanoseconds: 200_000_000)
        guard let data = try? Data(contentsOf: url),
              let quotes = try? JSONDecoder().decode([Quote].self, from: data) else { return [] }
        return quotes
    }

    private func index(_ quotes: [Quote]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: quotes.map { ($0.code, $0.micros) })
    }
}
