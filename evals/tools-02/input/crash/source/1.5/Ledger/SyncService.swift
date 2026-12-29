import Foundation
import LedgerKit

struct RemoteChange: Codable {
    var id: Int
    var payee: String
    var minorUnits: Int
    var revision: Int
}

final class SyncService {
    private let store: LedgerStore
    private let queue = DispatchQueue(label: "com.example.ledger.sync", qos: .utility)
    private var revisions: [Int: Int] = [:]
    private var journal: [String] = []

    init(store: LedgerStore) {
        self.store = store
    }

    var appliedCount: Int {
        revisions.count
    }

    func reset() {
        queue.async {
            self.revisions.removeAll()
            self.journal.removeAll()
        }
    }

    func pull(from url: URL) {
        queue.async {
            guard let data = try? Data(contentsOf: url),
                  let changes = try? JSONDecoder().decode([RemoteChange].self, from: data) else { return }
            self.merge(changes)
        }
    }

    private func merge(_ changes: [RemoteChange]) {
        for change in changes {
            if let known = revisions[change.id], known >= change.revision {
                record("stale \(change.id) r\(change.revision)")
                flush()
                continue
            }
            revisions[change.id] = change.revision
            apply(change)
        }
        record("merged \(changes.count)")
    }

    private func apply(_ change: RemoteChange) {
        DispatchQueue.main.async { [store] in
            guard var transaction = store.transaction(id: change.id) else { return }
            transaction.payee = change.payee
            transaction.amount.minorUnits = change.minorUnits
            store.replace(transaction)
        }
    }

    private func record(_ entry: String) {
        let stamp = Int(Date().timeIntervalSince1970)
        journal.append("\(stamp) \(entry)")
    }

    func flush() {
        queue.sync {
            let url = LedgerStore.documentsDirectory.appendingPathComponent("sync.log")
            try? journal.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
