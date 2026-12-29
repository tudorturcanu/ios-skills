import UIKit

@MainActor
final class DemoRunner {
    private let coordinator: AppCoordinator
    private let cycles: Int
    private let pause: UInt64 = 180_000_000

    init(coordinator: AppCoordinator, cycles: Int) {
        self.coordinator = coordinator
        self.cycles = cycles
    }

    func start() {
        Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            for index in 1...cycles {
                await runCycle()
                print("cycle \(index) done")
                fflush(stdout)
            }
            print("idle")
            fflush(stdout)
        }
    }

    private func runCycle() async {
        await step(AlbumListViewController.self) { $0.openSearch() }
        await step(SearchViewController.self) { $0.enter(query: "harbor") }
        await step(SearchViewController.self) { $0.close() }

        await step(AlbumListViewController.self) { $0.openAlbum(at: 0) }
        await step(GridViewController.self) { $0.toggleFavorite(at: 1) }
        await step(GridViewController.self) { $0.openPhoto(at: 2) }

        await step(PhotoDetailViewController.self) { $0.showInfo() }
        await step(InfoViewController.self) { $0.close() }

        await step(PhotoDetailViewController.self) { $0.edit() }
        await step(EditorViewController.self) { $0.nudgeExposure() }
        await step(EditorViewController.self) { $0.showFilters() }
        await step(FilterPickerViewController.self) { $0.choose(index: 2) }
        await step(FilterPickerViewController.self) { $0.close() }
        await step(EditorViewController.self) { $0.close() }

        await step(PhotoDetailViewController.self) { $0.showComments() }
        await step(CommentsViewController.self) { $0.close() }

        await step(PhotoDetailViewController.self) { $0.share() }
        await step(ShareViewController.self) { $0.pick(index: 0) }
        await step(ShareViewController.self) { $0.close() }

        await step(PhotoDetailViewController.self) { $0.playSlideshow() }
        await step(SlideshowViewController.self) { $0.close() }

        await step(PhotoDetailViewController.self) { $0.goBack() }
        await step(GridViewController.self) { $0.goBack() }
    }

    private func step<Screen: UIViewController>(_ type: Screen.Type, _ action: (Screen) -> Void) async {
        for _ in 0..<50 {
            if let screen = coordinator.topViewController as? Screen, !screen.isBeingDismissed {
                action(screen)
                break
            }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        try? await Task.sleep(nanoseconds: pause)
    }
}
