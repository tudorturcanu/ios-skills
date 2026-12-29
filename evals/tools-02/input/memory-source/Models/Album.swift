import Foundation

struct Album: Hashable, Identifiable {
    let id: Int
    let name: String
    let summary: String
    let photoCount: Int
}
