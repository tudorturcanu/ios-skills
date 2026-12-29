import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    try ModelContainer(for: Note.self, Label.self, Attachment.self, configurations: ModelConfiguration(url: url))
}
