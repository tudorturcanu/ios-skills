import Foundation
import SwiftData

func makeContainer(url: URL) throws -> ModelContainer {
    let schema = Schema(versionedSchema: GreenhouseSchemaV2.self)
    return try ModelContainer(
        for: schema,
        migrationPlan: GreenhouseMigrationPlan.self,
        configurations: ModelConfiguration(schema: schema, url: url)
    )
}
