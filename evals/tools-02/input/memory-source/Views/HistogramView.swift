import UIKit

final class HistogramView: UIView {
    var values: [CGFloat] = [] {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.1, alpha: 1)
        layer.cornerRadius = 6
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard !values.isEmpty, let context = UIGraphicsGetCurrentContext() else { return }
        context.setFillColor(UIColor.systemTeal.cgColor)
        let width = rect.width / CGFloat(values.count)
        for (index, value) in values.enumerated() {
            let height = rect.height * min(max(value, 0), 1)
            context.fill(CGRect(x: CGFloat(index) * width,
                                y: rect.height - height,
                                width: width - 1,
                                height: height))
        }
    }
}
