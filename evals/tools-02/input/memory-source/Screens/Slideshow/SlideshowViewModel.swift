import Foundation

@MainActor
final class SlideshowViewModel {
    var onShow: ((Photo) -> Void)?

    private let photos: [Photo]
    private var index: Int
    private var timer: Timer?
    private var isRunning = false

    init(photos: [Photo], startingAt identifier: Int) {
        self.photos = photos
        self.index = photos.firstIndex { $0.id == identifier } ?? 0
    }

    func play() {
        isRunning = true
        showCurrent()
        guard timer == nil else { return }
        let interval = SettingsStore.shared.slideshowInterval
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated {
                self.advance()
            }
        }
    }

    func pause() {
        isRunning = false
    }

    private func advance() {
        guard isRunning, !photos.isEmpty else { return }
        index = (index + 1) % photos.count
        showCurrent()
    }

    private func showCurrent() {
        guard photos.indices.contains(index) else { return }
        onShow?(photos[index])
    }
}
