import UIKit

final class EditorViewController: UIViewController {
    var onRequestFilters: (() -> Void)?
    var onDone: (() -> Void)?

    private let viewModel: EditorViewModel
    private let preview = UIImageView()
    private let histogram = HistogramView()
    private let slider = UISlider()
    private var autosave: Timer?
    private var sliderValue: Float = 0

    init(viewModel: EditorViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let width = view.bounds.width

        preview.frame = CGRect(x: 0, y: 100, width: width, height: width)
        preview.contentMode = .scaleAspectFit
        view.addSubview(preview)

        histogram.frame = CGRect(x: 16, y: preview.frame.maxY + 12, width: width - 32, height: 60)
        view.addSubview(histogram)

        slider.frame = CGRect(x: 16, y: histogram.frame.maxY + 16, width: width - 32, height: 30)
        slider.minimumValue = -0.3
        slider.maximumValue = 0.3
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        view.addSubview(slider)

        let undo = UIButton(type: .system, primaryAction: UIAction(title: "Undo") { [unowned self] _ in
            viewModel.undo()
        })
        undo.frame = CGRect(x: 16, y: slider.frame.maxY + 16, width: 80, height: 36)
        view.addSubview(undo)

        let filters = UIButton(type: .system, primaryAction: UIAction(title: "Filters") { [unowned self] _ in
            showFilters()
        })
        filters.frame = CGRect(x: width - 96, y: slider.frame.maxY + 16, width: 80, height: 36)
        view.addSubview(filters)

        viewModel.onRender = { [weak self] image, bins in
            self?.preview.image = image
            self?.histogram.values = bins
        }
        viewModel.render()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        autosave = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.viewModel.saveDraftIfNeeded()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        autosave?.invalidate()
        autosave = nil
        viewModel.saveDraftIfNeeded()
    }

    @objc private func sliderChanged() {
        viewModel.adjustExposure(by: Double(slider.value - sliderValue))
        sliderValue = slider.value
    }

    func nudgeExposure() {
        slider.value = 0.1
        sliderChanged()
    }

    func apply(_ preset: FilterPreset) {
        viewModel.apply(preset)
    }

    func showFilters() {
        onRequestFilters?()
    }

    func close() {
        onDone?()
    }
}
