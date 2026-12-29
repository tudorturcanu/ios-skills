import UIKit

final class AlbumCell: UITableViewCell {
    static let reuseIdentifier = "album"

    func configure(with album: Album, theme: Theme) {
        var content = defaultContentConfiguration()
        content.text = album.name
        content.secondaryText = "\(album.summary) · \(album.photoCount) photos"
        content.textProperties.color = theme.text
        content.secondaryTextProperties.color = theme.text.withAlphaComponent(0.6)
        contentConfiguration = content
        backgroundColor = theme.surface
        accessoryType = .disclosureIndicator
    }
}
