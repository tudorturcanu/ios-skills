import UIKit

private final class FrameRelay {
    weak var view: ShimmerView?

    init(view: ShimmerView) {
        self.view = view
    }

    @objc func tick(_ link: CADisplayLink) {
        view?.step(link.timestamp)
    }
}

final class ShimmerView: UIView {
    private let gradient = CAGradientLayer()
    private var link: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        gradient.colors = [UIColor.clear.cgColor,
                           UIColor.white.withAlphaComponent(0.18).cgColor,
                           UIColor.clear.cgColor]
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        layer.addSublayer(gradient)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            link?.invalidate()
            link = nil
        } else if link == nil {
            let relay = FrameRelay(view: self)
            let link = CADisplayLink(target: relay, selector: #selector(FrameRelay.tick(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    fileprivate func step(_ time: CFTimeInterval) {
        let offset = CGFloat(time.truncatingRemainder(dividingBy: 2) / 2)
        gradient.locations = [NSNumber(value: Double(offset) - 0.3),
                              NSNumber(value: Double(offset)),
                              NSNumber(value: Double(offset) + 0.3)]
    }
}
