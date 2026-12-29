import Foundation
import SwiftData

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
