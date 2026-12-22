import CoreGraphics
import ImageIO
import UIKit

/// A photo that has been taken or picked, made ready to review and to keep.
nonisolated struct Shot: Sendable {
    /// What gets saved: upright, at most `ShotProcessor.savedPixels` on its long side, and
    /// re-encoded, which leaves behind whatever the original carried (a location, say).
    let jpeg: Data
    /// A smaller copy for the screen.
    let preview: UIImage
    /// Missing when the photo could not be measured.
    let quality: PhotoQuality?
}

/// Turns the bytes of a photo into a `Shot`.
nonisolated enum ShotProcessor {
    static let savedPixels = 2048
    static let previewPixels = 1000
    /// The long side of the grayscale copy the quality is measured on. It is this small on
    /// purpose: at full size, sensor noise reads as fine detail and hides a blurred photo.
    static let measuredPixels = 256

    /// Decodes, resizes and measures away from the main actor.
    static func prepare(_ data: Data) async -> Shot? {
        await Task.detached(priority: .userInitiated) {
            make(from: data)
        }.value
    }

    static func make(from data: Data) -> Shot? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let full = thumbnail(source, maxPixel: savedPixels),
              let small = thumbnail(source, maxPixel: previewPixels),
              let jpeg = UIImage(cgImage: full).jpegData(compressionQuality: 0.85) else { return nil }
        return Shot(jpeg: jpeg, preview: UIImage(cgImage: small), quality: quality(of: full))
    }

    /// The picture at `source`, upright and at most `maxPixel` on its long side.
    static func thumbnail(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func quality(of image: CGImage) -> PhotoQuality? {
        let scale = min(1, Double(measuredPixels) / Double(max(image.width, image.height)))
        let width = Int(Double(image.width) * scale)
        let height = Int(Double(image.height) * scale)
        guard width >= 3, height >= 3 else { return nil }

        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        return pixels.withUnsafeBufferPointer { gray in
            let count = Double(gray.count)
            var histogram = [Int](repeating: 0, count: 256)
            var sum = 0.0
            var sumOfSquares = 0.0
            for value in gray {
                histogram[Int(value)] += 1
                sum += Double(value)
                sumOfSquares += Double(value) * Double(value)
            }
            let mean = sum / count
            let contrast = sumOfSquares / count - mean * mean

            var seen = 0
            var highlights = 255
            for level in 0..<256 {
                seen += histogram[level]
                if Double(seen) >= count * 0.9 {
                    highlights = level
                    break
                }
            }
            let clipped = Double(histogram[250...].reduce(0, +)) / count

            // Variance of the Laplacian: how much each pixel differs from its neighbors.
            var edgeSum = 0.0
            var edgeSumOfSquares = 0.0
            for y in 1..<(height - 1) {
                for x in 1..<(width - 1) {
                    let index = y * width + x
                    let edge = Double(
                        4 * Int(gray[index])
                            - Int(gray[index - 1]) - Int(gray[index + 1])
                            - Int(gray[index - width]) - Int(gray[index + width])
                    )
                    edgeSum += edge
                    edgeSumOfSquares += edge * edge
                }
            }
            let inner = Double((width - 2) * (height - 2))
            let detail = edgeSumOfSquares / inner - (edgeSum / inner) * (edgeSum / inner)

            return PhotoQuality(
                highlights: Double(highlights) / 255,
                clipped: clipped,
                // A picture with no contrast at all has no detail to speak of.
                sharpness: contrast > 1 ? detail / contrast : 0
            )
        }
    }
}
