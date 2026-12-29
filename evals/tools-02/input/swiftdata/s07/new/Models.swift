import Foundation
import SwiftData

enum LibrarySchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Book.self, Shelf.self] }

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
}

enum LibrarySchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Book.self, Shelf.self, Author.self] }

    @Model
    final class Book {
        var title: String
        var authorName: String?
        var pageCount: Int
        var finishedAt: Date?
        var shelf: Shelf?
        var author: Author?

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

    @Model
    final class Author {
        var name: String
        @Relationship(inverse: \Book.author) var books: [Book] = []

        init(name: String) {
            self.name = name
        }
    }
}

enum LibrarySchemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { [Book.self, Shelf.self, Author.self] }

    @Model
    final class Book {
        var title: String
        var pageCount: Int
        var finishedAt: Date?
        var shelf: Shelf?
        var author: Author?

        init(title: String, pageCount: Int, finishedAt: Date? = nil) {
            self.title = title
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

    @Model
    final class Author {
        var name: String
        @Relationship(inverse: \Book.author) var books: [Book] = []

        init(name: String) {
            self.name = name
        }
    }
}

typealias Book = LibrarySchemaV3.Book
typealias Shelf = LibrarySchemaV3.Shelf
typealias Author = LibrarySchemaV3.Author

enum LibraryMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [LibrarySchemaV1.self, LibrarySchemaV2.self, LibrarySchemaV3.self]
    }

    static var stages: [MigrationStage] { [addAuthors, dropAuthorName] }

    static let addAuthors = MigrationStage.custom(
        fromVersion: LibrarySchemaV1.self,
        toVersion: LibrarySchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            var authors: [String: LibrarySchemaV2.Author] = [:]
            for book in try context.fetch(FetchDescriptor<LibrarySchemaV2.Book>()) {
                guard let name = book.authorName else { continue }
                if let existing = authors[name] {
                    book.author = existing
                } else {
                    let author = LibrarySchemaV2.Author(name: name)
                    context.insert(author)
                    book.author = author
                    authors[name] = author
                }
            }
            try context.save()
        }
    )

    static let dropAuthorName = MigrationStage.lightweight(
        fromVersion: LibrarySchemaV2.self,
        toVersion: LibrarySchemaV3.self
    )
}
