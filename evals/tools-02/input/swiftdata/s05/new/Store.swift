import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Course.self, Student.self, Instructor.self, configurations: ModelConfiguration(url: url))
}
