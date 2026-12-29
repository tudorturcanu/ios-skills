import Foundation

/// An amount in minor units (cents, pence, and so on) of one currency.
public struct Money: Codable, Hashable, Comparable {
    public var minorUnits: Int
    public var currency: CurrencyCode

    public init(minorUnits: Int, currency: CurrencyCode) {
        self.minorUnits = minorUnits
        self.currency = currency
    }

    public static func zero(_ currency: CurrencyCode) -> Money {
        Money(minorUnits: 0, currency: currency)
    }

    public var isNegative: Bool { minorUnits < 0 }

    public var isZero: Bool { minorUnits == 0 }

    public var negated: Money {
        Money(minorUnits: -minorUnits, currency: currency)
    }

    public var magnitude: Money {
        Money(minorUnits: abs(minorUnits), currency: currency)
    }

    public static func < (lhs: Money, rhs: Money) -> Bool {
        lhs.minorUnits < rhs.minorUnits
    }

    public static func + (lhs: Money, rhs: Money) -> Money {
        Money(minorUnits: lhs.minorUnits + rhs.minorUnits, currency: lhs.currency)
    }

    public static func - (lhs: Money, rhs: Money) -> Money {
        Money(minorUnits: lhs.minorUnits - rhs.minorUnits, currency: lhs.currency)
    }

    /// Splits the amount into equal shares. Leftover minor units go to the first shares.
    @inlinable
    public func allocated(into parts: Int) -> [Money] {
        precondition(parts > 0, "a share count is required")
        let base = minorUnits / parts
        var remainder = minorUnits - base * parts
        var shares: [Money] = []
        shares.reserveCapacity(parts)
        for _ in 0..<parts {
            let extra = remainder > 0 ? 1 : (remainder < 0 ? -1 : 0)
            remainder -= extra
            shares.append(Money(minorUnits: base + extra, currency: currency))
        }
        return shares
    }

    public var formatted: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.rawValue
        formatter.locale = Locale(identifier: "en_US")
        let value = Decimal(minorUnits) / Decimal(currency.minorPerUnit)
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value) \(currency.rawValue)"
    }
}
