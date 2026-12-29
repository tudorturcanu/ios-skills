import UIKit

final class InfoViewController: UIViewController {
    private let viewModel: InfoViewModel
    private let tags: TagService
    private let stack = UIStackView()
    private let statusLabel = UILabel()
    private let tagLabel = UILabel()

    init(viewModel: InfoViewModel, tags: TagService) {
        self.viewModel = viewModel
        self.tags = tags
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        stack.axis = .vertical
        stack.spacing = 10
        stack.frame = CGRect(x: 20, y: 80, width: view.bounds.width - 40, height: 260)
        view.addSubview(stack)

        for (name, value) in viewModel.rows {
            let label = UILabel()
            label.text = "\(name): \(value)"
            stack.addArrangedSubview(label)
        }
        stack.addArrangedSubview(statusLabel)
        stack.addArrangedSubview(tagLabel)

        viewModel.onStatus = { [weak self] text in
            self?.statusLabel.text = text
        }
        viewModel.startWatching()

        tags.suggestions(for: viewModel.photo) { [weak self] names in
            self?.tagLabel.text = names.map { "#\($0)" }.joined(separator: " ")
        }
    }

    func close() {
        presentingViewController?.dismiss(animated: false)
    }
}
