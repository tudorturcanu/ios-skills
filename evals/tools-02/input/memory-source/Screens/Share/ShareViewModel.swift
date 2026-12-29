import Foundation

struct ShareDestination: Equatable {
    let name: String
    let symbol: String

    static let all = [
        ShareDestination(name: "Messages", symbol: "message"),
        ShareDestination(name: "Mail", symbol: "envelope"),
        ShareDestination(name: "Files", symbol: "folder")
    ]
}

@MainActor
final class ShareViewModel: ExportJobDelegate {
    var onStatus: ((String) -> Void)?

    let destinations = ShareDestination.all
    private let photo: Photo
    private let exporter: ExportService

    init(photo: Photo, exporter: ExportService) {
        self.photo = photo
        self.exporter = exporter
    }

    var headline: String {
        "Share \(photo.title)"
    }

    func prepare() {
        let job = ExportJob(photo: photo, quality: SettingsStore.shared.exportQuality)
        job.delegate = self
        exporter.start(job)
        onStatus?("Preparing")
    }

    nonisolated func exportJob(_ job: ExportJob, didProduce byteCount: Int) {
        let formatted = ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
        MainActor.assumeIsolated {
            onStatus?("Ready · \(formatted)")
        }
    }
}
