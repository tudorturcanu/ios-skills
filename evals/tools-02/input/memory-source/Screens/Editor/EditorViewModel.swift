import UIKit

@MainActor
final class EditorViewModel {
    let photo: Photo
    var onRender: ((UIImage, [CGFloat]) -> Void)?

    private let images: ImagePipeline
    private let log: EventLog
    private let stack = AdjustmentStack()
    private var preset = FilterPreset.all[0]
    private var savedCount = 0

    init(photo: Photo, images: ImagePipeline, log: EventLog) {
        self.photo = photo
        self.images = images
        self.log = log
        stack.onChange = { [weak self] in
            MainActor.assumeIsolated {
                self?.render()
            }
        }
    }

    func render() {
        let exposure = CGFloat(stack.total(of: .exposure))
        let image = images.render(photo,
                                  size: CGSize(width: 360, height: 360),
                                  saturation: preset.saturation,
                                  brightness: min(1, preset.brightness + exposure))
        let bins = (0..<24).map { index -> CGFloat in
            let position = CGFloat(index) / 24
            return max(0.05, 1 - abs(position - (preset.brightness + exposure) * 0.7) * 2)
        }
        onRender?(image, bins)
    }

    func adjustExposure(by amount: Double) {
        stack.push(Adjustment(kind: .exposure, value: amount))
    }

    func apply(_ preset: FilterPreset) {
        self.preset = preset
        stack.push(Adjustment(kind: .preset, value: Double(preset.saturation)))
    }

    func undo() {
        stack.undo()
    }

    func saveDraftIfNeeded() {
        guard stack.items.count != savedCount else { return }
        savedCount = stack.items.count
        log.record("draft \(photo.id) saved")
    }
}
