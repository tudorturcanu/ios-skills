import Foundation

struct Adjustment: Equatable {
    enum Kind: String {
        case exposure
        case contrast
        case warmth
        case preset
    }

    let kind: Kind
    let value: Double
}

final class AdjustmentStack {
    var onChange: (() -> Void)?

    private(set) var items: [Adjustment] = []
    private var undone: [Adjustment] = []

    func push(_ adjustment: Adjustment) {
        items.append(adjustment)
        undone.removeAll()
        onChange?()
    }

    func undo() {
        guard let last = items.popLast() else { return }
        undone.append(last)
        onChange?()
    }

    func redo() {
        guard let next = undone.popLast() else { return }
        items.append(next)
        onChange?()
    }

    func total(of kind: Adjustment.Kind) -> Double {
        items.filter { $0.kind == kind }.reduce(0) { $0 + $1.value }
    }
}
