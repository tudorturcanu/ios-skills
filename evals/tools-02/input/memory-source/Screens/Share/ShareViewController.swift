import UIKit

final class ShareViewController: UIViewController {
    weak var delegate: ShareViewControllerDelegate?

    private let viewModel: ShareViewModel
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()

    init(viewModel: ShareViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let width = view.bounds.width

        titleLabel.frame = CGRect(x: 20, y: 80, width: width - 40, height: 30)
        titleLabel.text = viewModel.headline
        view.addSubview(titleLabel)

        for (index, destination) in viewModel.destinations.enumerated() {
            var configuration = UIButton.Configuration.gray()
            configuration.title = destination.name
            configuration.image = UIImage(systemName: destination.symbol)
            configuration.imagePadding = 8
            let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
                self?.pick(index: index)
            })
            button.frame = CGRect(x: 20, y: 130 + CGFloat(index) * 56, width: width - 40, height: 46)
            view.addSubview(button)
        }

        statusLabel.frame = CGRect(x: 20, y: 320, width: width - 40, height: 24)
        view.addSubview(statusLabel)

        viewModel.onStatus = { [weak self] text in
            self?.statusLabel.text = text
        }
        viewModel.prepare()
    }

    func pick(index: Int) {
        guard viewModel.destinations.indices.contains(index) else { return }
        delegate?.shareViewController(self, didPick: viewModel.destinations[index])
    }

    func close() {
        delegate?.shareViewControllerDidClose(self)
    }
}
