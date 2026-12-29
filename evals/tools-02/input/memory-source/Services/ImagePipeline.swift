import UIKit

final class ImagePipeline {
    private let cache: ThumbnailCache

    init(cache: ThumbnailCache) {
        self.cache = cache
    }

    func thumbnail(for photo: Photo) -> UIImage {
        let key = "thumb-\(photo.id)"
        if let cached = cache.image(for: key) {
            return cached
        }
        let image = render(photo, size: CGSize(width: 120, height: 120))
        cache.insert(image, for: key)
        return image
    }

    func preview(for photo: Photo) -> UIImage {
        render(photo, size: CGSize(width: 390, height: 390))
    }

    func render(_ photo: Photo, size: CGSize, saturation: CGFloat = 0.6, brightness: CGFloat = 0.8) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(hue: photo.hue, saturation: saturation, brightness: brightness, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(hue: photo.hue, saturation: saturation, brightness: brightness * 0.6, alpha: 1).setFill()
            let hill = UIBezierPath()
            hill.move(to: CGPoint(x: 0, y: size.height))
            hill.addLine(to: CGPoint(x: size.width * 0.35, y: size.height * 0.45))
            hill.addLine(to: CGPoint(x: size.width * 0.6, y: size.height * 0.7))
            hill.addLine(to: CGPoint(x: size.width * 0.8, y: size.height * 0.55))
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.close()
            hill.fill()
            UIColor.white.withAlphaComponent(0.85).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: size.width * 0.68,
                                                     y: size.height * 0.14,
                                                     width: size.width * 0.16,
                                                     height: size.width * 0.16))
        }
    }
}
