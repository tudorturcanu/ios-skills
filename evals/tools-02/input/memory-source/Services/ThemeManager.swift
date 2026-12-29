import UIKit

struct Theme: Equatable {
    let background: UIColor
    let surface: UIColor
    let text: UIColor
    let accent: UIColor

    static let dark = Theme(background: .black,
                            surface: UIColor(white: 0.12, alpha: 1),
                            text: .white,
                            accent: .systemTeal)

    static let light = Theme(background: .white,
                             surface: UIColor(white: 0.95, alpha: 1),
                             text: .black,
                             accent: .systemIndigo)
}

@MainActor
final class ThemeManager {
    static let didChange = Notification.Name("ThemeManagerDidChange")

    private(set) var current: Theme = .dark
    private let center = NotificationCenter.default

    func select(_ theme: Theme) {
        guard theme != current else { return }
        current = theme
        center.post(name: Self.didChange, object: self)
    }

    func observe(_ apply: @escaping (Theme) -> Void) -> NSObjectProtocol {
        apply(current)
        return center.addObserver(forName: Self.didChange, object: self, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                apply(self.current)
            }
        }
    }

    nonisolated func stopObserving(_ token: NSObjectProtocol) {
        NotificationCenter.default.removeObserver(token)
    }
}
