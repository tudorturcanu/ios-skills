import Foundation
import SwiftData

@Model
final class Book {
    var title: String
    var authorName: String?
    var pageCount: Int
    var finishedAt: Date?
    var shelf: Shelf?

    init(title: String, authorName: String? = nil, pageCount: Int, finishedAt: Date? = nil) {
        self.title = title
        self.authorName = authorName
        self.pageCount = pageCount
        self.finishedAt = finishedAt
    }
}

@Model
final class Shelf {
    var name: String
    var position: Int
    @Relationship(inverse: \Book.shelf) var books: [Book] = []

    init(name: String, position: Int) {
        self.name = name
        self.position = position
    }
}
