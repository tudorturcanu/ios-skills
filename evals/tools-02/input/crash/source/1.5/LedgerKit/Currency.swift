import Foundation

public enum CurrencyCode: String, Codable, CaseIterable {
    case usd = "USD"
    case eur = "EUR"
    case chf = "CHF"
    case gbp = "GBP"
    case jpy = "JPY"
    case vnd = "VND"
    case idr = "IDR"
    case sek = "SEK"
    case cad = "CAD"

    public var minorPerUnit: Int {
        switch self {
        case .jpy, .vnd: return 1
        default: return 100
        }
    }
}

/// Rates are expressed against one US dollar, in millionths.
public struct RateTable {
    private var micros: [CurrencyCode: Int]

    public init(micros: [CurrencyCode: Int]) {
        self.micros = micros
    }

    public static let standard = RateTable(micros: [
        .usd: 1_000_000,
        .eur: 921_400,
        .chf: 884_700,
        .gbp: 787_300,
        .jpy: 151_220_000,
        .vnd: 25_410_000_000,
        .idr: 16_220_000_000,
        .sek: 10_480_000,
        .cad: 1_362_000,
    ])

    public var supported: [CurrencyCode] {
        micros.keys.sorted { $0.rawValue < $1.rawValue }
    }

    public func rate(for currency: CurrencyCode) -> Int {
        micros[currency] ?? 1_000_000
    }

    public mutating func update(_ currency: CurrencyCode, micros value: Int) {
        micros[currency] = value
    }

    public func convert(_ amount: Money, to target: CurrencyCode) -> Money {
        if amount.currency == target { return amount }
        let source = rate(for: amount.currency)
        let destination = rate(for: target)
        let inDollars = amount.minorUnits * 1_000_000 / source
        let normalised = inDollars * 100 / amount.currency.minorPerUnit
        let scaled = normalised * destination
        let result = scaled / 1_000_000 * target.minorPerUnit / 100
        return Money(minorUnits: result, currency: target)
    }
}
