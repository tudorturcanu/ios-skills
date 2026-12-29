import UIKit

@MainActor
final class AppCoordinator: Coordinator {
    let environment: AppEnvironment
    private let window: UIWindow
    private let navigation = UINavigationController()
    private var memoryObserver: NSObjectProtocol?

    init(window: UIWindow, environment: AppEnvironment) {
        self.window = window
        self.environment = environment
        super.init()
    }

    var topViewController: UIViewController? {
        var current: UIViewController? = navigation
        while let presented = current?.presentedViewController {
            current = presented
        }
        if let stack = current as? UINavigationController {
            return stack.topViewController
        }
        return current
    }

    func start() {
        let viewModel = AlbumListViewModel(library: environment.library)
        let list = AlbumListViewController(viewModel: viewModel, themes: environment.themes)
        list.onSelectAlbum = { [weak self] album in self?.showAlbum(album) }
        list.onSearch = { [weak self] in self?.showSearch() }
        navigation.viewControllers = [list]
        window.rootViewController = navigation
        window.makeKeyAndVisible()

        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                self.environment.cache.removeAll()
                self.environment.log.record("memory warning")
            }
        }
    }

    private func showAlbum(_ album: Album) {
        let coordinator = AlbumCoordinator(navigation: navigation, album: album, environment: environment)
        coordinator.onFinish = { [weak self, weak coordinator] in
            self?.release(coordinator)
        }
        adopt(coordinator)
        coordinator.start()
    }

    private func showSearch() {
        let coordinator = SearchCoordinator(presenter: navigation, environment: environment)
        coordinator.onFinish = { [weak self, weak coordinator] in
            self?.release(coordinator)
        }
        adopt(coordinator)
        coordinator.start()
    }
}
