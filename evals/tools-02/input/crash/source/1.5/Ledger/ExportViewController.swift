import UIKit
import LedgerKit

final class ExportViewController: UIViewController {
    private let store: LedgerStore
    private let spinner = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private var pending: [String] = []

    init(store: LedgerStore) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        statusLabel.textAlignment = .center
        statusLabel.text = "Preparing statement"
        for subview in [spinner, statusLabel] as [UIView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 16),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        spinner.stopAnimating()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        start()
    }

    private func start() {
        spinner.startAnimating()
        pending = store.transactions.map { "\($0.date.timeIntervalSince1970);\($0.payee);\($0.signedMinorUnits)" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.finish()
        }
    }

    private func finish() {
        ReceiptExporter(store: store).write(pending.joined(separator: "\n"), name: "statement.txt")
        spinner.stopAnimating()
        statusLabel.text = "Exported \(pending.count) entries"
    }
}
