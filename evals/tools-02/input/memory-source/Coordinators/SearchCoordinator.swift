import UIKit

@MainActor
final class SearchCoordinator: Coordinator {
    var onFinish: (() -> Void)?

    private weak var presenter: UIViewController?
    private let environment: AppEnvironment

    init(presenter: UIViewController, environment: AppEnvironment) {
        self.presenter = presenter
        self.environment = environment
        super.init()
    }

    func start() {
        let viewModel = SearchViewModel(index: environment.searchIndex)
        let controller = SearchViewController(viewModel: viewModel)
        controller.onClose = { [weak self] in
            self?.presenter?.dismiss(animated: false)
            self?.onFinish?()
        }
        controller.modalPresentationStyle = .fullScreen
        presenter?.present(controller, animated: false)
    }
}
