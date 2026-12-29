import Foundation
import SwiftData

enum GreenhouseSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Plant.self, Room.self, WateringEvent.self] }

    @Model
    final class Plant {
        var nickname: String
        var species: String
        var acquiredAt: Date
        var lightNeeds: String?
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
}

enum GreenhouseSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Plant.self, Room.self, WateringEvent.self] }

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
        var usedFertiliser: Bool = false
        var plant: Plant?

        init(date: Date, millilitres: Int) {
            self.date = date
            self.millilitres = millilitres
        }
    }
}

typealias Plant = GreenhouseSchemaV2.Plant
typealias Room = GreenhouseSchemaV2.Room
typealias WateringEvent = GreenhouseSchemaV2.WateringEvent

enum GreenhouseMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [GreenhouseSchemaV1.self, GreenhouseSchemaV2.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: GreenhouseSchemaV1.self, toVersion: GreenhouseSchemaV2.self)]
    }
}
