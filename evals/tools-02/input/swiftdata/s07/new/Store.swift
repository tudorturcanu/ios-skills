import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let schema = Schema(versionedSchema: LibrarySchemaV3.self)
    return try ModelContainer(
        for: schema,
        migrationPlan: LibraryMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, url: url)
    )
}
