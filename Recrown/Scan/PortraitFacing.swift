import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Which way the head in a picture looks, as the picture has it.
nonisolated enum PictureFacing: Equatable, Sendable {
    /// At the camera, more or less.
    case camera
    /// At the left edge of the picture: seen from the side, nose on the left.
    case leftEdge
    /// At the right edge of the picture.
    case rightEdge
    /// No face to be found: the back of a head, or nothing Vision takes for a face.
    case noFace
}

/// Reads which way the head in a drawn picture looks, on the phone, with Vision.
///
/// It is what decides whether a picture of a side is the model service's left view or its
/// right one. The photo it was drawn from does not say: people turn either way when asked
/// for a side, and a picture can come out mirrored.
nonisolated enum PortraitFacing {
    /// How far from the camera, in radians, a face is turned before it counts as seen from
    /// the side. A true profile reads as about 1.5.
    static let sideways = 0.5

    static func of(_ picture: Data) -> PictureFacing {
        guard let source = CGImageSourceCreateWithData(picture as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return .noFace }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (properties?[kCGImagePropertyOrientation] as? UInt32)
            .flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up

        if let yaw = yaw(in: image, orientation) {
            return facing(yaw: yaw)
        }
        // Vision misses a head that fills its picture, a head in profile most of all, and
        // finds it once there is room around it. So a picture with no face found is looked
        // at once more, set in a wider plain one.
        if let wider = roomy(image), let yaw = yaw(in: wider, orientation) {
            return facing(yaw: yaw)
        }
        return .noFace
    }

    /// How far the largest face in a picture is turned, or nil where no face is found. The
    /// largest face is the person's: anyone else in a picture is further away.
    private static func yaw(in image: CGImage, _ orientation: CGImagePropertyOrientation) -> Double? {
        let request = VNDetectFaceRectanglesRequest()
        do {
            try VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:]).perform([request])
        } catch {
            return nil
        }
        func size(_ face: VNFaceObservation) -> CGFloat {
            face.boundingBox.width * face.boundingBox.height
        }
        guard let face = request.results?.max(by: { size($0) < size($1) }) else { return nil }
        return face.yaw?.doubleValue ?? 0
    }

    /// The picture, no more than `longSide` pixels long, in the middle of a plain grey one
    /// `room` times as wide and as tall.
    static func roomy(_ image: CGImage, longSide: CGFloat = 1024, room: CGFloat = 1.8) -> CGImage? {
        let scale = min(1, longSide / CGFloat(max(image.width, image.height, 1)))
        let size = CGSize(width: (CGFloat(image.width) * scale).rounded(), height: (CGFloat(image.height) * scale).rounded())
        let canvas = CGSize(width: (size.width * room).rounded(), height: (size.height * room).rounded())
        guard size.width >= 1, size.height >= 1,
              let context = CGContext(
                  data: nil,
                  width: Int(canvas.width),
                  height: Int(canvas.height),
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { return nil }
        context.setFillColor(CGColor(red: 0.78, green: 0.78, blue: 0.78, alpha: 1))
        context.fill(CGRect(origin: .zero, size: canvas))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(
            x: ((canvas.width - size.width) / 2).rounded(),
            y: ((canvas.height - size.height) / 2).rounded(),
            width: size.width,
            height: size.height
        ))
        return context.makeImage()
    }

    /// Vision's yaw is above zero for a face turned toward the right edge of the picture
    /// and below zero for one turned toward the left edge.
    static func facing(yaw: Double) -> PictureFacing {
        if yaw > sideways { return .rightEdge }
        if yaw < -sideways { return .leftEdge }
        return .camera
    }
}
