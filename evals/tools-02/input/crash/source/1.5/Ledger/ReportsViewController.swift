import UIKit
import LedgerKit

final class ReportsViewController: UITableViewController {
    enum Mode {
        case summary
        case categories
        case trend(Int)
        case payees
    }

    private let store: LedgerStore
    private var lines: [BreakdownLine] = []
    private var mode: Mode = .summary

    init(store: LedgerStore) {
        self.store = store
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "line")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if lines.isEmpty { reload() }
    }

    func show(_ mode: Mode) {
        self.mode = mode
        reload()
    }

    private func reload() {
        let builder = ReportBuilder(store: store)
        switch mode {
        case .summary:
            lines = builder.summary()
        case .categories:
            lines = builder.categoryBreakdown()
        case .trend(let year):
            lines = builder.monthlyTrend(year: year)
        case .payees:
            lines = builder.topPayees()
        }
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        lines.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "line", for: indexPath)
        let line = lines[indexPath.row]
        var content = UIListContentConfiguration.valueCell()
        content.text = line.title
        content.secondaryText = line.amount.formatted
        cell.contentConfiguration = content
        return cell
    }
}
