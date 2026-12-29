import Foundation
import SwiftData

@Model
final class Gathering {
    var title: String
    var startsAt: Date
    var venue: String?
    @Relationship(inverse: \Guest.gatherings) var guests: [Guest] = []
    @Relationship(deleteRule: .cascade, inverse: \Chore.gathering) var chores: [Chore] = []

    init(title: String, startsAt: Date, venue: String? = nil) {
        self.title = title
        self.startsAt = startsAt
        self.venue = venue
    }
}

@Model
final class Guest {
    var name: String
    var dietaryNote: String?
    var gatherings: [Gathering] = []

    init(name: String, dietaryNote: String? = nil) {
        self.name = name
        self.dietaryNote = dietaryNote
    }
}

@Model
final class Chore {
    var label: String
    var isDone: Bool
    var gathering: Gathering?

    init(label: String, isDone: Bool = false) {
        self.label = label
        self.isDone = isDone
    }
}
