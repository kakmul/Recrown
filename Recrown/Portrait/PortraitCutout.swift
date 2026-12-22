import CoreGraphics
import ImageIO
import UIKit

/// A portrait with nothing behind the person, and where the head is in it.
nonisolated struct PortraitCutout: Equatable, @unchecked Sendable {
    let image: UIImage
    /// Where the head is, in shares of the picture's width and height.
    private(set) var frame: Frame
    /// What of the picture has the person on it, in shares of its width and height.
    let bounds: CGRect
    /// The empty share of the width beside the head, on the side that has less of it.
    let margin: Double
    private let outline: [Row]

    nonisolated struct Frame: Equatable, Sendable {
        /// Middle of the head, across.
        var center: Double
        /// Top of the hair.
        var top: Double
        /// From the top of the hair to the chin.
        var height: Double
    }

    /// The left and right edge of the person at one height.
    private struct Row: Equatable {
        var left: Double
        var right: Double
    }

    /// Nil for something that isn't a picture, and for a picture without a transparent
    /// background.
    init?(_ data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return nil }
        self.init(image)
    }

    init?(_ image: CGImage) {
        guard let rows = Self.rows(of: image), let frame = Self.frame(of: rows, aspect: Double(image.width) / Double(image.height)) else { return nil }
        self.image = UIImage(cgImage: image)
        self.frame = frame
        outline = Self.smoothed(rows, from: frame.top)
        bounds = Self.bounds(of: rows)
        margin = Self.margin(of: rows, beside: frame)
    }

    static func == (one: PortraitCutout, other: PortraitCutout) -> Bool {
        one.image === other.image && one.frame == other.frame
    }

    var aspect: CGFloat {
        image.size.width / max(image.size.height, 1)
    }

    /// The person's edges at a height, both in shares of the picture.
    func edges(at height: Double) -> (left: Double, right: Double) {
        let place = min(max(height, 0), 1) * Double(outline.count - 1)
        let index = min(Int(place), outline.count - 2)
        let (above, below, t) = (outline[index], outline[index + 1], place - Double(index))
        return (above.left + (below.left - above.left) * t, above.right + (below.right - above.right) * t)
    }

    /// Two portraits of the same pose are laid out alike, so the face keeps its place and only
    /// the hair differs. One that came out framed another way keeps its own layout.
    func framed(like other: PortraitCutout) -> PortraitCutout {
        guard abs(aspect - other.aspect) < 0.01,
              abs(frame.center - other.frame.center) < 0.04,
              abs(frame.top - other.frame.top) < 0.06,
              abs(frame.height - other.frame.height) < 0.07 else { return self }
        var framed = self
        framed.frame = other.frame
        return framed
    }

    // MARK: - Finding the head

    private static let columns = 128
    private static let rowCount = 192
    /// How tall a head with its hair is, for its width with the ears.
    private static let headShape = 1.36

    /// The person's edges in each of a number of rows, or nil in a row without them. Nil when
    /// the picture has no transparent background.
    private static func rows(of image: CGImage) -> [Row?]? {
        let width = columns, height = rowCount
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return nil }
        let isSolid = { (x: Int, y: Int) in pixels[(y * width + x) * 4 + 3] > 127 }
        // The top corners are behind the person in every upright portrait.
        guard !isSolid(1, 1), !isSolid(width - 2, 1) else { return nil }
        return (0..<height).map { y in
            guard let left = (0..<width).first(where: { isSolid($0, y) }),
                  let right = (0..<width).last(where: { isSolid($0, y) }) else { return nil }
            return Row(left: Double(left) / Double(width), right: Double(right + 1) / Double(width))
        }
    }

    /// Reads the head off the outline: it is as wide as the outline gets before it narrows to
    /// the neck.
    private static func frame(of rows: [Row?], aspect: Double) -> Frame? {
        let count = Double(rows.count)
        guard let first = rows.firstIndex(where: { ($0.map { $0.right - $0.left } ?? 0) > 0.05 }) else { return nil }
        let end = min(rows.count, first + Int(count * 0.7))
        var widest = Row(left: 0.5, right: 0.5)
        var hasNeck = false
        for row in rows[first..<end].compactMap({ $0 }) {
            let (width, most) = (row.right - row.left, widest.right - widest.left)
            if width > most {
                widest = row
            } else if most > 0.15, width < most * 0.8 {
                hasNeck = true
                break
            }
        }
        if !hasNeck {
            // Long hair hides the neck. The brow is about a fifth of the picture below the
            // top of the hair in the framing the picture was asked for.
            let brow = min(first + Int(count * 0.2), rows.count - 1)
            widest = rows[brow] ?? widest
        }
        let height = (widest.right - widest.left) * aspect * headShape
        return Frame(
            center: (widest.left + widest.right) / 2,
            top: Double(first) / count,
            // The head was asked to be about half as tall as the picture.
            height: min(max(height, 0.3), 0.64)
        )
    }

    private static func bounds(of rows: [Row?]) -> CGRect {
        // Single strands that stand out don't count.
        let solid = rows.enumerated().compactMap { index, row in
            row.flatMap { $0.right - $0.left > 0.05 ? (index, $0) : nil }
        }
        guard let first = solid.first, let last = solid.last else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let left = solid.map(\.1.left).min() ?? 0
        let right = solid.map(\.1.right).max() ?? 1
        let count = Double(rows.count)
        return CGRect(x: left, y: Double(first.0) / count, width: right - left, height: Double(last.0 + 1 - first.0) / count)
    }

    private static func margin(of rows: [Row?], beside frame: Frame) -> Double {
        let count = Double(rows.count)
        // Down to the mouth: the shoulders below may run off the picture.
        let head = rows[Int(frame.top * count)..<min(Int((frame.top + frame.height * 0.8) * count), rows.count)].compactMap { $0 }
        return max(min(head.map(\.left).min() ?? 0, 1 - (head.map(\.right).max() ?? 1)), 0)
    }

    /// The outline without the flutter of single strands, and closed above the hair.
    private static func smoothed(_ rows: [Row?], from top: Double) -> [Row] {
        var filled: [Row] = []
        for row in rows {
            filled.append(row ?? filled.last ?? Row(left: 0.5, right: 0.5))
        }
        return filled.indices.map { index in
            let near = filled[max(index - 3, 0)...min(index + 3, filled.count - 1)]
            return Row(
                left: near.reduce(0) { $0 + $1.left } / Double(near.count),
                right: near.reduce(0) { $0 + $1.right } / Double(near.count)
            )
        }
    }
}
