import Foundation
import SwiftData

enum ClubSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Member.self, Visit.self] }

    @Model
    final class Member {
        var email: String
        var displayName: String
        var tier: String
        var joinedAt: Date
        @Relationship(deleteRule: .cascade, inverse: \Visit.member) var visits: [Visit] = []

        init(email: String, displayName: String, tier: String, joinedAt: Date) {
            self.email = email
            self.displayName = displayName
            self.tier = tier
            self.joinedAt = joinedAt
        }
    }

    @Model
    final class Visit {
        var checkedInAt: Date
        var area: String
        var member: Member?

        init(checkedInAt: Date, area: String) {
            self.checkedInAt = checkedInAt
            self.area = area
        }
    }
}

enum ClubSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Member.self, Visit.self] }

    @Model
    final class Member {
        var email: String
        var displayName: String
        var tier: String
        var joinedAt: Date
        @Attribute(.unique) var lookupKey: String?
        @Relationship(deleteRule: .cascade, inverse: \Visit.member) var visits: [Visit] = []

        init(email: String, displayName: String, tier: String, joinedAt: Date) {
            self.email = email
            self.displayName = displayName
            self.tier = tier
            self.joinedAt = joinedAt
        }
    }

    @Model
    final class Visit {
        var checkedInAt: Date
        var area: String
        var member: Member?

        init(checkedInAt: Date, area: String) {
            self.checkedInAt = checkedInAt
            self.area = area
        }
    }
}

typealias Member = ClubSchemaV2.Member
typealias Visit = ClubSchemaV2.Visit

enum ClubMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [ClubSchemaV1.self, ClubSchemaV2.self] }
    static var stages: [MigrationStage] { [fillLookupKeys] }

    static let fillLookupKeys = MigrationStage.custom(
        fromVersion: ClubSchemaV1.self,
        toVersion: ClubSchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            for member in try context.fetch(FetchDescriptor<ClubSchemaV2.Member>()) {
                member.lookupKey = member.email
                    .trimmingCharacters(in: .whitespaces)
                    .lowercased()
            }
            try context.save()
        }
    )
}
