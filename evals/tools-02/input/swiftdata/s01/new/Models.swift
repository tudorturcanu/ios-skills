import Foundation
import SwiftData

@Model
final class Workout {
    var title: String
    var date: Date
    var durationMinutes: Int
    @Attribute(originalName: "notes") var journal: String?
    @Relationship(deleteRule: .cascade, inverse: \ExerciseSet.workout) var sets: [ExerciseSet] = []

    init(title: String, date: Date, durationMinutes: Int, journal: String? = nil) {
        self.title = title
        self.date = date
        self.durationMinutes = durationMinutes
        self.journal = journal
    }
}

@Model
final class ExerciseSet {
    var exercise: String
    var reps: Int
    var weightKg: Double
    var order: Int
    var workout: Workout?

    init(exercise: String, reps: Int, weightKg: Double, order: Int) {
        self.exercise = exercise
        self.reps = reps
        self.weightKg = weightKg
        self.order = order
    }
}

@Model
final class BodyMeasurement {
    var takenAt: Date
    var weightKg: Double
    var waistCm: Double?

    init(takenAt: Date, weightKg: Double, waistCm: Double? = nil) {
        self.takenAt = takenAt
        self.weightKg = weightKg
        self.waistCm = waistCm
    }
}
