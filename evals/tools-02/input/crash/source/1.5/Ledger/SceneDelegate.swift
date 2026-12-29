import UIKit
import LedgerKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var router: Router?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let store = LedgerStore.load()
        let tabs = UITabBarController()
        tabs.viewControllers = [
            wrap(TransactionsViewController(store: store), title: "Activity", symbol: "list.bullet"),
            wrap(ReportsViewController(store: store), title: "Reports", symbol: "chart.bar"),
            wrap(BudgetViewController(store: store), title: "Budget", symbol: "envelope"),
            wrap(CategoriesViewController(store: store), title: "Categories", symbol: "folder"),
        ]

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = tabs
        window.makeKeyAndVisible()
        self.window = window

        let router = Router(store: store, tabs: tabs)
        self.router = router
        router.enqueue(launchURLs() + connectionOptions.urlContexts.map(\.url))
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        router?.enqueue(URLContexts.map(\.url))
    }

    private func wrap(_ controller: UIViewController, title: String, symbol: String) -> UINavigationController {
        controller.title = title
        let navigation = UINavigationController(rootViewController: controller)
        navigation.tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: symbol), tag: 0)
        return navigation
    }

    private func launchURLs() -> [URL] {
        let arguments = ProcessInfo.processInfo.arguments
        var urls: [URL] = []
        for (index, argument) in arguments.enumerated() where argument == "-route" {
            if index + 1 < arguments.count, let url = URL(string: arguments[index + 1]) {
                urls.append(url)
            }
        }
        return urls
    }
}
