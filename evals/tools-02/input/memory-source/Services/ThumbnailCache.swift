import UIKit

final class ThumbnailEntry {
    let key: String
    let image: UIImage
    var lastUsed: Int

    init(key: String, image: UIImage, lastUsed: Int) {
        self.key = key
        self.image = image
        self.lastUsed = lastUsed
    }
}

final class ThumbnailCache {
    private let capacity: Int
    private var entries: [String: ThumbnailEntry] = [:]
    private var clock = 0

    init(capacity: Int) {
        self.capacity = capacity
    }

    func image(for key: String) -> UIImage? {
        guard let entry = entries[key] else { return nil }
        clock += 1
        entry.lastUsed = clock
        return entry.image
    }

    func insert(_ image: UIImage, for key: String) {
        clock += 1
        entries[key] = ThumbnailEntry(key: key, image: image, lastUsed: clock)
        trim()
    }

    func removeAll() {
        entries.removeAll()
    }

    private func trim() {
        while entries.count > capacity {
            guard let oldest = entries.values.min(by: { $0.lastUsed < $1.lastUsed }) else { return }
            entries[oldest.key] = nil
        }
    }
}
