import Foundation
import SwiftData

@Model
final class Course {
    var code: String
    var title: String
    var credits: Int
    @Relationship(originalName: "students", inverse: \Student.schedule) var roster: [Student] = []
    var instructor: Instructor?

    init(code: String, title: String, credits: Int) {
        self.code = code
        self.title = title
        self.credits = credits
    }
}

@Model
final class Student {
    var fullName: String
    @Attribute(.unique) var badgeNumber: String?
    var enrolledYear: Int
    var schedule: [Course] = []

    init(fullName: String, badgeNumber: String? = nil, enrolledYear: Int) {
        self.fullName = fullName
        self.badgeNumber = badgeNumber
        self.enrolledYear = enrolledYear
    }
}

@Model
final class Instructor {
    var fullName: String
    var office: String?
    @Relationship(inverse: \Course.instructor) var teaching: [Course] = []

    init(fullName: String, office: String? = nil) {
        self.fullName = fullName
        self.office = office
    }
}
