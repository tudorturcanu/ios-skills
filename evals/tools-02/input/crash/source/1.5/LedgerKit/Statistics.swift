import Foundation

public struct Statistics {
    public let values: [Int]

    public init(_ amounts: [Money]) {
        values = amounts.map(\.minorUnits).sorted()
    }

    public var total: Int {
        values.reduce(0, +)
    }

    public var mean: Int {
        values.isEmpty ? 0 : total / values.count
    }

    public var median: Int {
        guard !values.isEmpty else { return 0 }
        let middle = values.count / 2
        if values.count % 2 == 0 {
            return (values[middle - 1] + values[middle]) / 2
        }
        return values[middle]
    }

    public var largest: Int {
        values.last ?? 0
    }
}
