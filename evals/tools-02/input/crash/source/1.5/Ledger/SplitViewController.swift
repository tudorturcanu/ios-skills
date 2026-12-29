import UIKit
import LedgerKit

final class SplitViewController: UIViewController {
    private let transaction: Transaction
    private let resultLabel = UILabel()
    private let field = UITextField()

    init(transaction: Transaction) {
        self.transaction = transaction
        super.init(nibName: nil, bundle: nil)
        title = "Split"
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        field.placeholder = "Number of people"
        field.keyboardType = .numberPad
        field.borderStyle = .roundedRect
        resultLabel.numberOfLines = 0
        let button = UIButton(type: .system, primaryAction: UIAction(title: "Split bill") { [weak self] _ in
            self?.splitTapped()
        })
        let stack = UIStackView(arrangedSubviews: [field, button, resultLabel])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    func fill(people: String) {
        loadViewIfNeeded()
        field.text = people
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationItem.prompt = transaction.displayPayee
    }

    func splitTapped() {
        let people = Int(field.text ?? "") ?? 0
        let shares = transaction.amount.allocated(into: people)
        resultLabel.text = shares.enumerated()
            .map { "Person \($0.offset + 1): \($0.element.formatted)" }
            .joined(separator: "\n")
    }
}
