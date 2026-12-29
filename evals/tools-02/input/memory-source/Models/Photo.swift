import UIKit

struct Photo: Hashable, Identifiable {
    let id: Int
    let albumID: Int
    let title: String
    let location: String
    let camera: String
    let takenAt: Date
    let hue: CGFloat
    let tags: [String]

    var subtitle: String {
        "\(location) · \(Photo.dateFormatter.string(from: takenAt))"
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}
