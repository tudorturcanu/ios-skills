import Foundation

final class FavoritesObservation {
    weak var owner: AnyObject?
    let handler: (Set<Int>) -> Void

    init(owner: AnyObject, handler: @escaping (Set<Int>) -> Void) {
        self.owner = owner
        self.handler = handler
    }
}

final class FavoritesStore {
    private(set) var identifiers: Set<Int> = []
    private var observations: [FavoritesObservation] = []

    func contains(_ id: Int) -> Bool {
        identifiers.contains(id)
    }

    func toggle(_ id: Int) {
        if identifiers.contains(id) {
            identifiers.remove(id)
        } else {
            identifiers.insert(id)
        }
        publish()
    }

    func addObserver(_ owner: AnyObject, handler: @escaping (Set<Int>) -> Void) {
        prune()
        observations.append(FavoritesObservation(owner: owner, handler: handler))
        handler(identifiers)
    }

    private func publish() {
        prune()
        for observation in observations {
            observation.handler(identifiers)
        }
    }

    private func prune() {
        observations.removeAll { $0.owner == nil }
    }
}
