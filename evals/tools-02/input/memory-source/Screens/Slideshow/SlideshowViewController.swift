import UIKit

final class SlideshowViewController: UIViewController {
    private let viewModel: SlideshowViewModel
    private let images: ImagePipeline
    private let imageView = UIImageView()
    private let captionLabel = UILabel()
    private var chromeTimer: Timer?

    init(viewModel: SlideshowViewModel, images: ImagePipeline) {
        self.viewModel = viewModel
        self.images = images
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        imageView.frame = view.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        imageView.contentMode = .scaleAspectFit
        view.addSubview(imageView)

        captionLabel.frame = CGRect(x: 20, y: view.bounds.height - 80, width: view.bounds.width - 40, height: 24)
        captionLabel.textColor = .white
        captionLabel.textAlignment = .center
        view.addSubview(captionLabel)

        viewModel.onShow = { [weak self] photo in
            guard let self else { return }
            imageView.image = images.preview(for: photo)
            captionLabel.text = photo.title
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.play()
        chromeTimer = Timer.scheduledTimer(timeInterval: 4,
                                           target: self,
                                           selector: #selector(hideCaption),
                                           userInfo: nil,
                                           repeats: false)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        viewModel.pause()
        chromeTimer?.invalidate()
        chromeTimer = nil
    }

    @objc private func hideCaption() {
        UIView.animate(withDuration: 0.4) {
            self.captionLabel.alpha = 0
        }
    }

    func close() {
        presentingViewController?.dismiss(animated: false)
    }
}
