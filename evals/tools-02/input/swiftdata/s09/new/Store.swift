import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let schema = Schema(versionedSchema: ClubSchemaV2.self)
    return try ModelContainer(
        for: schema,
        migrationPlan: ClubMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, url: url)
    )
}
