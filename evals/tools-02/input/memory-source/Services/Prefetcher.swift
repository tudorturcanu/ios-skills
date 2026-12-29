import UIKit

final class PrefetchJob {
    let identifier = UUID()
    let photos: [Photo]
    private(set) var isCancelled = false

    init(photos: [Photo]) {
        self.photos = photos
    }

    func cancel() {
        isCancelled = true
    }
}

@MainActor
final class Prefetcher {
    private let pipeline: ImagePipeline
    private var inFlight: [UUID: PrefetchJob] = [:]

    init(pipeline: ImagePipeline) {
        self.pipeline = pipeline
    }

    @discardableResult
    func warm(_ photos: [Photo]) -> UUID {
        let job = PrefetchJob(photos: photos)
        inFlight[job.identifier] = job
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.run(job)
        }
        return job.identifier
    }

    func cancel(_ identifier: UUID) {
        inFlight[identifier]?.cancel()
    }

    private func run(_ job: PrefetchJob) {
        defer { inFlight[job.identifier] = nil }
        guard !job.isCancelled else { return }
        for photo in job.photos {
            _ = pipeline.thumbnail(for: photo)
        }
    }
}
