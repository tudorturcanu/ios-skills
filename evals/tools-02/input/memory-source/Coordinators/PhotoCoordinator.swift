import UIKit

@MainActor
final class PhotoCoordinator: Coordinator {
    var onFinish: (() -> Void)?

    private unowned let navigation: UINavigationController
    private let photo: Photo
    private let environment: AppEnvironment
    private weak var detail: PhotoDetailViewController?

    init(navigation: UINavigationController, photo: Photo, environment: AppEnvironment) {
        self.navigation = navigation
        self.photo = photo
        self.environment = environment
        super.init()
    }

    func start() {
        let viewModel = PhotoDetailViewModel(photo: photo,
                                             favorites: environment.favorites,
                                             usage: environment.usage,
                                             images: environment.images)
        let controller = PhotoDetailViewController(viewModel: viewModel, themes: environment.themes)
        controller.onAction = { [weak self] action in self?.handle(action) }
        controller.onClose = { [weak self] in self?.onFinish?() }
        detail = controller
        navigation.pushViewController(controller, animated: false)
    }

    private func handle(_ action: DetailAction) {
        switch action {
        case .info: showInfo()
        case .edit: showEditor()
        case .comments: showComments()
        case .share: showShare()
        case .slideshow: showSlideshow()
        }
    }

    private func present(_ controller: UIViewController) {
        controller.modalPresentationStyle = .fullScreen
        detail?.present(controller, animated: false)
    }

    private func showInfo() {
        let viewModel = InfoViewModel(photo: photo, sync: environment.sync)
        present(InfoViewController(viewModel: viewModel, tags: TagService()))
    }

    private func showEditor() {
        guard let detail else { return }
        let coordinator = EditorCoordinator(presenter: detail, photo: photo, environment: environment)
        coordinator.onFinish = { [weak self, weak coordinator] in
            self?.release(coordinator)
        }
        adopt(coordinator)
        coordinator.start()
    }

    private func showComments() {
        let viewModel = CommentsViewModel(photo: photo, store: environment.comments)
        present(CommentsViewController(viewModel: viewModel, themes: environment.themes))
    }

    private func showShare() {
        guard let detail else { return }
        let coordinator = ShareCoordinator(presenter: detail, photo: photo, environment: environment)
        adopt(coordinator)
        coordinator.onFinish = { [weak self] in
            self?.environment.log.record("share closed")
            self?.release(coordinator)
        }
        coordinator.start()
    }

    private func showSlideshow() {
        let photos = environment.library.photos(inAlbum: photo.albumID)
        let viewModel = SlideshowViewModel(photos: photos, startingAt: photo.id)
        present(SlideshowViewController(viewModel: viewModel, images: environment.images))
    }
}
