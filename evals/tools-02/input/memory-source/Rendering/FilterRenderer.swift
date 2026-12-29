import UIKit

struct FilterPreset: Equatable {
    let name: String
    let saturation: CGFloat
    let brightness: CGFloat

    static let all = [
        FilterPreset(name: "Original", saturation: 0.6, brightness: 0.8),
        FilterPreset(name: "Vivid", saturation: 0.9, brightness: 0.85),
        FilterPreset(name: "Mono", saturation: 0.0, brightness: 0.75),
        FilterPreset(name: "Dusk", saturation: 0.45, brightness: 0.55),
        FilterPreset(name: "Faded", saturation: 0.3, brightness: 0.92)
    ]
}

@MainActor
protocol FilterRendererDelegate: AnyObject {
    func filterRenderer(_ renderer: FilterRenderer, didRender image: UIImage, at index: Int)
    func filterRendererDidFinish(_ renderer: FilterRenderer)
}

@MainActor
final class FilterRenderer {
    var delegate: FilterRendererDelegate?

    private let photo: Photo
    private let pipeline: ImagePipeline
    private var queue: [(Int, FilterPreset)] = []

    init(photo: Photo, pipeline: ImagePipeline) {
        self.photo = photo
        self.pipeline = pipeline
    }

    func renderPreviews(_ presets: [FilterPreset]) {
        queue = Array(presets.enumerated()).map { ($0.offset, $0.element) }
        renderNext()
    }

    private func renderNext() {
        guard !queue.isEmpty else {
            delegate?.filterRendererDidFinish(self)
            return
        }
        let (index, preset) = queue.removeFirst()
        let image = pipeline.render(photo,
                                    size: CGSize(width: 90, height: 90),
                                    saturation: preset.saturation,
                                    brightness: preset.brightness)
        delegate?.filterRenderer(self, didRender: image, at: index)
        DispatchQueue.main.async { [weak self] in
            self?.renderNext()
        }
    }
}
