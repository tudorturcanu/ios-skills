import UIKit

protocol ExportJobDelegate: AnyObject {
    func exportJob(_ job: ExportJob, didProduce byteCount: Int)
}

final class ExportJob {
    var delegate: ExportJobDelegate?
    let photo: Photo
    let quality: Double

    init(photo: Photo, quality: Double) {
        self.photo = photo
        self.quality = quality
    }

    func finish(with data: Data?) {
        delegate?.exportJob(self, didProduce: data?.count ?? 0)
        delegate = nil
    }
}

final class ExportService {
    private let pipeline: ImagePipeline
    private let log: EventLog

    init(pipeline: ImagePipeline, log: EventLog) {
        self.pipeline = pipeline
        self.log = log
    }

    func start(_ job: ExportJob) {
        log.record("export \(job.photo.id)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [pipeline] in
            let image = pipeline.preview(for: job.photo)
            job.finish(with: image.jpegData(compressionQuality: job.quality))
        }
    }
}
