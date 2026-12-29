import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var coordinator: AppCoordinator?
    private var runner: DemoRunner?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene,
              let delegate = UIApplication.shared.delegate as? AppDelegate else { return }

        let window = UIWindow(windowScene: windowScene)
        let coordinator = AppCoordinator(window: window, environment: delegate.environment)
        coordinator.start()
        self.window = window
        self.coordinator = coordinator

        let cycles = UserDefaults.standard.integer(forKey: "cycles")
        if cycles > 0 {
            let runner = DemoRunner(coordinator: coordinator, cycles: cycles)
            runner.start()
            self.runner = runner
        }
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        coordinator?.environment.log.record("background")
    }
}
