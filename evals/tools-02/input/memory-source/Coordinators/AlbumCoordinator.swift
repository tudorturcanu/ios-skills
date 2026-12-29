import UIKit

@MainActor
final class AlbumCoordinator: Coordinator {
    var onFinish: (() -> Void)?

    private unowned let navigation: UINavigationController
    private let album: Album
    private let environment: AppEnvironment

    init(navigation: UINavigationController, album: Album, environment: AppEnvironment) {
        self.navigation = navigation
        self.album = album
        self.environment = environment
        super.init()
    }

    func start() {
        let viewModel = GridViewModel(album: album,
                                      library: environment.library,
                                      favorites: environment.favorites,
                                      prefetcher: environment.prefetcher)
        let grid = GridViewController(viewModel: viewModel, images: environment.images)
        grid.onSelect = { [weak self] photo in self?.showPhoto(photo) }
        grid.onClose = { [weak self] in self?.onFinish?() }
        navigation.pushViewController(grid, animated: false)
    }

    private func showPhoto(_ photo: Photo) {
        let coordinator = PhotoCoordinator(navigation: navigation, photo: photo, environment: environment)
        coordinator.onFinish = { [weak self, weak coordinator] in
            self?.release(coordinator)
        }
        adopt(coordinator)
        coordinator.start()
    }
}
