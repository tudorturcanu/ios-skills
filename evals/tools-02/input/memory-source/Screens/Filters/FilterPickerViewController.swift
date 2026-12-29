import UIKit

final class FilterPickerViewController: UIViewController {
    private let viewModel: FilterPickerViewModel
    private let scroll = UIScrollView()
    private let shimmer = ShimmerView()
    private var buttons: [UIButton] = []

    init(viewModel: FilterPickerViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scroll.frame = CGRect(x: 0, y: view.bounds.midY - 70, width: view.bounds.width, height: 140)
        view.addSubview(scroll)

        for (index, preset) in viewModel.presets.enumerated() {
            let button = UIButton(type: .custom)
            button.frame = CGRect(x: 12 + CGFloat(index) * 102, y: 10, width: 90, height: 90)
            button.accessibilityLabel = preset.name
            button.addAction(UIAction { [weak self] _ in
                self?.choose(index: index)
            }, for: .touchUpInside)
            scroll.addSubview(button)
            buttons.append(button)

            let caption = UILabel(frame: CGRect(x: button.frame.minX, y: 106, width: 90, height: 20))
            caption.text = preset.name
            caption.textColor = .white
            caption.textAlignment = .center
            scroll.addSubview(caption)
        }
        scroll.contentSize = CGSize(width: CGFloat(viewModel.presets.count) * 102 + 12, height: 140)

        shimmer.frame = scroll.frame
        view.addSubview(shimmer)

        viewModel.onPreview = { [weak self] image, index in
            self?.buttons[index].setImage(image, for: .normal)
        }
        viewModel.onReady = { [weak self] in
            self?.shimmer.isHidden = true
        }
        viewModel.load()
    }

    func choose(index: Int) {
        viewModel.select(index)
    }

    func close() {
        presentingViewController?.dismiss(animated: false)
    }
}
