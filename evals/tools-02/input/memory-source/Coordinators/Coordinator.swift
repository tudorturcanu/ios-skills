import UIKit

@MainActor
class Coordinator {
    private(set) var children: [Coordinator] = []

    func adopt(_ child: Coordinator) {
        children.append(child)
    }

    func release(_ child: Coordinator?) {
        guard let child else { return }
        children.removeAll { $0 === child }
    }
}
