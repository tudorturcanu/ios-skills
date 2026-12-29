import UIKit
import LedgerKit

final class BudgetViewController: UITableViewController {
    private let store: LedgerStore

    init(store: LedgerStore) {
        self.store = store
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "envelope")
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Distribute",
            primaryAction: UIAction { [weak self] _ in
                guard let self else { return }
                self.distribute(Money(minorUnits: 100_000, currency: self.store.homeCurrency))
            }
        )
    }

    func resetAllocations() {
        let envelopes = store.envelopes.map { envelope -> Envelope in
            var cleared = envelope
            cleared.allotted = Money.zero(envelope.allotted.currency)
            return cleared
        }
        store.setEnvelopes(envelopes)
        if isViewLoaded { tableView.reloadData() }
    }

    func distribute(_ income: Money) {
        var envelopes = store.envelopes
        let targets = envelopes.indices.filter { envelopes[$0].selected }
        let shares = income.allocated(into: targets.count)
        for (position, index) in targets.enumerated() {
            envelopes[index].allotted = envelopes[index].allotted + shares[position]
        }
        store.setEnvelopes(envelopes)
        if isViewLoaded { tableView.reloadData() }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        store.envelopes.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "envelope", for: indexPath)
        let envelope = store.envelopes[indexPath.row]
        var content = UIListContentConfiguration.valueCell()
        content.text = envelope.name
        content.secondaryText = envelope.allotted.formatted
        cell.contentConfiguration = content
        cell.accessoryType = envelope.selected ? .checkmark : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        var envelopes = store.envelopes
        envelopes[indexPath.row].selected.toggle()
        store.setEnvelopes(envelopes)
        tableView.reloadRows(at: [indexPath], with: .automatic)
    }
}
