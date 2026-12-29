import Foundation
import SwiftData

@Model
final class Plant {
    var nickname: String
    var species: String
    var acquiredAt: Date
    var lightNeeds: String?
    var retiredAt: Date?
    var room: Room?
    @Relationship(deleteRule: .cascade, inverse: \WateringEvent.plant) var waterings: [WateringEvent] = []

    init(nickname: String, species: String, acquiredAt: Date, lightNeeds: String? = nil) {
        self.nickname = nickname
        self.species = species
        self.acquiredAt = acquiredAt
        self.lightNeeds = lightNeeds
    }
}

@Model
final class Room {
    var name: String
    @Relationship(inverse: \Plant.room) var plants: [Plant] = []

    init(name: String) {
        self.name = name
    }
}

@Model
final class WateringEvent {
    var date: Date
    var millilitres: Int
    var plant: Plant?

    init(date: Date, millilitres: Int) {
        self.date = date
        self.millilitres = millilitres
    }
}
