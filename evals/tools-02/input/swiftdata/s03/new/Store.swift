import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let schema = Schema(versionedSchema: LedgerSchemaV2.self)
    return try ModelContainer(
        for: schema,
        migrationPlan: LedgerMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, url: url)
    )
}
