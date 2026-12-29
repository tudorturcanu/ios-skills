import Foundation
import SwiftData

@Model
final class Note {
    var title: String
    var body: String
    var editedAt: Date
    var isPinned: Bool
    @Relationship(originalName: "tags", inverse: \Label.notes) var labels: [Label] = []
    @Relationship(deleteRule: .cascade, inverse: \Attachment.note) var attachments: [Attachment] = []

    init(title: String, body: String, editedAt: Date, isPinned: Bool = false) {
        self.title = title
        self.body = body
        self.editedAt = editedAt
        self.isPinned = isPinned
    }
}

@Model
final class Label {
    var name: String
    var colorHex: String
    var notes: [Note] = []

    init(name: String, colorHex: String) {
        self.name = name
        self.colorHex = colorHex
    }
}

@Model
final class Attachment {
    var fileName: String
    var sizeInBytes: Int = 0
    var note: Note?

    init(fileName: String, sizeInBytes: Int) {
        self.fileName = fileName
        self.sizeInBytes = sizeInBytes
    }
}
