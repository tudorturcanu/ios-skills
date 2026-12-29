import UIKit

enum DetailAction: CaseIterable {
    case info
    case edit
    case comments
    case share
    case slideshow

    var symbol: String {
        switch self {
        case .info: return "info.circle"
        case .edit: return "slider.horizontal.3"
        case .comments: return "bubble.left"
        case .share: return "square.and.arrow.up"
        case .slideshow: return "play.circle"
        }
    }
}

final class DetailToolbarView: UIStackView {
    var onSelect: ((DetailAction) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .horizontal
        distribution = .fillEqually
        for action in DetailAction.allCases {
            let button = UIButton(type: .system)
            button.setImage(UIImage(systemName: action.symbol), for: .normal)
            button.addAction(UIAction { [weak self] _ in
                self?.onSelect?(action)
            }, for: .touchUpInside)
            addArrangedSubview(button)
        }
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func select(_ action: DetailAction) {
        onSelect?(action)
    }
}
