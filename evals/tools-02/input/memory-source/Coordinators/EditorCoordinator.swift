import UIKit

@MainActor
final class EditorCoordinator: Coordinator {
    var onFinish: (() -> Void)?

    private weak var presenter: UIViewController?
    private weak var editor: EditorViewController?
    private let photo: Photo
    private let environment: AppEnvironment

    init(presenter: UIViewController, photo: Photo, environment: AppEnvironment) {
        self.presenter = presenter
        self.photo = photo
        self.environment = environment
        super.init()
    }

    func start() {
        let viewModel = EditorViewModel(photo: photo, images: environment.images, log: environment.log)
        let controller = EditorViewController(viewModel: viewModel)
        controller.onRequestFilters = { [unowned self] in showFilters() }
        controller.onDone = { [weak self] in self?.finish() }
        controller.modalPresentationStyle = .fullScreen
        editor = controller
        presenter?.present(controller, animated: false)
    }

    private func showFilters() {
        let viewModel = FilterPickerViewModel(photo: photo, images: environment.images)
        viewModel.onSelect = { [weak editor] preset in
            editor?.apply(preset)
        }
        let picker = FilterPickerViewController(viewModel: viewModel)
        picker.modalPresentationStyle = .fullScreen
        editor?.present(picker, animated: false)
    }

    private func finish() {
        presenter?.dismiss(animated: false)
        onFinish?()
    }
}
