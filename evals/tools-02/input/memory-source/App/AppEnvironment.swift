import UIKit

@MainActor
final class AppEnvironment {
    let settings = SettingsStore.shared
    let log = EventLog.shared
    let themes = ThemeManager()
    let library = PhotoLibrary()
    let favorites = FavoritesStore()
    let comments = CommentStore()
    let usage = UsageRecorder()
    let sync = SyncService()
    let cache = ThumbnailCache(capacity: 8)
    private(set) lazy var images = ImagePipeline(cache: cache)
    private(set) lazy var prefetcher = Prefetcher(pipeline: images)
    private(set) lazy var searchIndex = SearchIndex(library: library)
    private(set) lazy var exporter = ExportService(pipeline: images, log: log)
}
