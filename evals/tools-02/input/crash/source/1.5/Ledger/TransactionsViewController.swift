import UIKit
import LedgerKit

final class TransactionsViewController: UITableViewController {
    private let store: LedgerStore
    private var visible: [Transaction] = []
    private(set) var showsArchived = false

    private let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    init(store: LedgerStore) {
        self.store = store
        super.init(style: .plain)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "transaction")
        store.observers.append { [weak self] in
            DispatchQueue.main.async { self?.reload() }
        }
        reload()
    }

    func reload() {
        visible = entries()
        tableView.reloadData()
    }

    private func entries() -> [Transaction] {
        store.transactions
            .filter { showsArchived || !$0.archived }
            .sorted { $0.date > $1.date }
    }

    func setShowsArchived(_ value: Bool) {
        showsArchived = value
        reload()
    }

    func archive(id: Int) {
        guard let row = visible.firstIndex(where: { $0.id == id }) else { return }
        store.archive(id: id)
        visible = entries()
        tableView.deleteRows(at: [IndexPath(row: row, section: 0)], with: .automatic)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        visible.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "transaction", for: indexPath)
        let transaction = visible[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = transaction.displayPayee
        content.secondaryText = "\(dayFormatter.string(from: transaction.date))  \(transaction.amount.formatted)"
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let id = visible[indexPath.row].id
        let action = UIContextualAction(style: .destructive, title: "Archive") { [weak self] _, _, done in
            self?.archive(id: id)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [action])
    }
}
