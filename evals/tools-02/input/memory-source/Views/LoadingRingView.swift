import UIKit

final class LoadingRingView: UIView {
    private let ring = CAShapeLayer()
    private var link: CADisplayLink?
    private var phase: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        ring.fillColor = UIColor.clear.cgColor
        ring.strokeColor = UIColor.white.cgColor
        ring.lineWidth = 3
        ring.strokeEnd = 0.7
        layer.addSublayer(ring)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        ring.frame = bounds
        ring.path = UIBezierPath(ovalIn: bounds.insetBy(dx: 3, dy: 3)).cgPath
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(advance(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func startAnimating() {
        isHidden = false
        link?.isPaused = false
    }

    func stopAnimating() {
        isHidden = true
        link?.isPaused = true
    }

    @objc private func advance(_ sender: CADisplayLink) {
        phase += CGFloat(sender.duration) * 4
        ring.setAffineTransform(CGAffineTransform(rotationAngle: phase))
    }
}
