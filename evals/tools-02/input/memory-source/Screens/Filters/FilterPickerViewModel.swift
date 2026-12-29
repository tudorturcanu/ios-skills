import UIKit

@MainActor
final class FilterPickerViewModel: FilterRendererDelegate {
    var onSelect: ((FilterPreset) -> Void)?
    var onPreview: ((UIImage, Int) -> Void)?
    var onReady: (() -> Void)?

    let presets = FilterPreset.all
    private let renderer: FilterRenderer

    init(photo: Photo, images: ImagePipeline) {
        renderer = FilterRenderer(photo: photo, pipeline: images)
    }

    func load() {
        renderer.delegate = self
        renderer.renderPreviews(presets)
    }

    func select(_ index: Int) {
        guard presets.indices.contains(index) else { return }
        onSelect?(presets[index])
    }

    func filterRenderer(_ renderer: FilterRenderer, didRender image: UIImage, at index: Int) {
        onPreview?(image, index)
    }

    func filterRendererDidFinish(_ renderer: FilterRenderer) {
        onReady?()
    }
}
