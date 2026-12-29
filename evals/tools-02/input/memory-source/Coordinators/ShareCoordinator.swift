import UIKit

@MainActor
protocol ShareViewControllerDelegate: AnyObject {
    func shareViewController(_ controller: ShareViewController, didPick destination: ShareDestination)
    func shareViewControllerDidClose(_ controller: ShareViewController)
}

@MainActor
final class ShareCoordinator: Coordinator, ShareViewControllerDelegate {
    var onFinish: (() -> Void)?

    private weak var presenter: UIViewController?
    private let photo: Photo
    private let environment: AppEnvironment

    init(presenter: UIViewController, photo: Photo, environment: AppEnvironment) {
        self.presenter = presenter
        self.photo = photo
        self.environment = environment
        super.init()
    }

    func start() {
        let viewModel = ShareViewModel(photo: photo, exporter: environment.exporter)
        let controller = ShareViewController(viewModel: viewModel)
        controller.delegate = self
        controller.modalPresentationStyle = .fullScreen
        presenter?.present(controller, animated: false)
    }

    func shareViewController(_ controller: ShareViewController, didPick destination: ShareDestination) {
        environment.log.record("share to \(destination.name)")
    }

    func shareViewControllerDidClose(_ controller: ShareViewController) {
        presenter?.dismiss(animated: false)
        onFinish?()
    }
}
