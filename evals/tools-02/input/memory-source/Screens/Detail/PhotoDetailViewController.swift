import UIKit

final class PhotoDetailViewController: UIViewController {
    var onAction: ((DetailAction) -> Void)?
    var onClose: (() -> Void)?

    private let viewModel: PhotoDetailViewModel
    private let themes: ThemeManager
    private let zoomView = ZoomableImageView()
    private let toolbar = DetailToolbarView()
    private let ring = LoadingRingView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
    private let captionLabel = UILabel()
    private let hintLabel = UILabel()
    private var themeToken: NSObjectProtocol?
    private var hasAppeared = false

    init(viewModel: PhotoDetailViewModel, themes: ThemeManager) {
        self.viewModel = viewModel
        self.themes = themes
        super.init(nibName: nil, bundle: nil)
        title = viewModel.photo.title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let width = view.bounds.width
        zoomView.frame = CGRect(x: 0, y: 110, width: width, height: width)
        view.addSubview(zoomView)

        ring.center = zoomView.center
        view.addSubview(ring)

        captionLabel.frame = CGRect(x: 16, y: zoomView.frame.maxY + 12, width: width - 32, height: 22)
        view.addSubview(captionLabel)

        hintLabel.frame = CGRect(x: 16, y: captionLabel.frame.maxY + 8, width: width - 32, height: 20)
        hintLabel.text = "Double-tap to zoom"
        hintLabel.font = .preferredFont(forTextStyle: .footnote)
        view.addSubview(hintLabel)

        toolbar.frame = CGRect(x: 0, y: view.bounds.height - 90, width: width, height: 50)
        toolbar.autoresizingMask = [.flexibleWidth, .flexibleTopMargin]
        toolbar.onSelect = { [weak self] action in
            self?.onAction?(action)
        }
        view.addSubview(toolbar)

        themeToken = themes.observe { [weak self] theme in
            self?.view.backgroundColor = theme.background
            self?.captionLabel.textColor = theme.text
            self?.hintLabel.textColor = theme.accent
            self?.toolbar.tintColor = theme.accent
        }

        viewModel.onImage = { [weak self] image in
            self?.zoomView.image = image
            self?.ring.stopAnimating()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            UIView.animate(withDuration: 0.3) {
                self.hintLabel.alpha = 0
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        captionLabel.text = viewModel.caption
        guard !hasAppeared else { return }
        hasAppeared = true
        ring.startAnimating()
        viewModel.appear()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent {
            viewModel.disappear()
            onClose?()
        }
    }

    deinit {
        if let themeToken {
            themes.stopObserving(themeToken)
        }
    }

    func showInfo() { toolbar.select(.info) }
    func edit() { toolbar.select(.edit) }
    func showComments() { toolbar.select(.comments) }
    func share() { toolbar.select(.share) }
    func playSlideshow() { toolbar.select(.slideshow) }

    func goBack() {
        navigationController?.popViewController(animated: false)
    }
}
