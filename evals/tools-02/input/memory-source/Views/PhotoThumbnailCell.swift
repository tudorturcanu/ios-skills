import UIKit

final class PhotoThumbnailCell: UICollectionViewCell {
    static let reuseIdentifier = "photo"

    private let imageView = UIImageView()
    private let badge = UIImageView(image: UIImage(systemName: "heart.fill"))

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.frame = contentView.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(imageView)

        badge.tintColor = .systemPink
        badge.frame = CGRect(x: 6, y: 6, width: 18, height: 16)
        contentView.addSubview(badge)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(image: UIImage, isFavorite: Bool) {
        imageView.image = image
        badge.isHidden = !isFavorite
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
    }
}
