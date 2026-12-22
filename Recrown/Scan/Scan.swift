import Foundation
import ImageIO
import UIKit

/// What a photo's pixels say about how well it can be compared later. Measured on the
/// device from a small grayscale copy. It is a hint for retaking, not a judgment of the hair.
nonisolated struct PhotoQuality: Codable, Equatable, Sendable {
    /// Brightness of the photo's lighter parts: the 90th percentile, 0 (black) to 1 (white).
    /// The mean would call a well-lit head of dark hair underexposed.
    var highlights: Double
    /// Share of the photo that is blown out to white, 0 to 1.
    var clipped: Double
    /// Detail relative to the photo's overall contrast, which makes it independent of
    /// exposure. Low when the photo is badly out of focus or shaken.
    var sharpness: Double

    nonisolated enum Issue: String, Codable, Sendable {
        case dark, bright, soft

        var title: String {
            switch self {
            case .dark: "Too dark"
            case .bright: "Washed out"
            case .soft: "Looks soft"
            }
        }

        var advice: String {
            switch self {
            case .dark: "Find brighter, even light and retake it."
            case .bright: "Step out of direct light and retake it."
            case .soft: "Hold still, or use the timer, and retake it."
            }
        }
    }

    // The limits are deliberately loose. They were set on a handful of stand-in pictures,
    // blurred and darkened by known amounts, not on photos of hair, so they only catch a
    // photo that is clearly unusable: a slightly soft one passes.
    static let darkBelow = 0.18
    static let clippedAbove = 0.35
    static let softBelow = 0.02

    var issue: Issue? {
        if highlights < Self.darkBelow { return .dark }
        if clipped > Self.clippedAbove { return .bright }
        if sharpness < Self.softBelow { return .soft }
        return nil
    }
}

/// One view of a scan. Its picture is kept by the `ScanStore`.
nonisolated struct ScanPhoto: Codable, Equatable, Sendable {
    var angle: ScanAngle
    /// Missing when the photo could not be measured.
    var quality: PhotoQuality?
}

/// Where the 3D model of a scan stands. The model itself is a file kept by the `ScanStore`.
nonisolated struct ScanModelRecord: Codable, Equatable, Sendable {
    nonisolated enum State: String, Codable, Sendable {
        case building, ready, failed
    }

    /// The model service's name for the job, kept so a job that was still running when the
    /// app closed can be picked up instead of started, and paid for, again.
    var jobID: String?
    var state: State
    /// What went wrong, worded for the person, when it failed.
    var failure: String?
}

/// A scan: the five views of the head taken in one sitting.
nonisolated struct Scan: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var date = Date.now
    var photos: [ScanPhoto]
    /// Missing until a 3D model has been asked for.
    var model: ScanModelRecord?

    /// The views that would be worth retaking, in the order they were taken.
    var flagged: [ScanPhoto] {
        photos.filter { $0.quality?.issue != nil }
    }
}

nonisolated extension ScanCadence {
    /// When the scan after one taken on `date` is due.
    func nextScan(after date: Date, calendar: Calendar = .current) -> Date {
        let step: DateComponents = switch self {
        case .biweekly: DateComponents(day: 14)
        case .monthly: DateComponents(month: 1)
        case .quarterly: DateComponents(month: 3)
        }
        return calendar.date(byAdding: step, to: date) ?? date
    }
}

/// Keeps scans on the device: a folder per scan, holding its photos and a description of them.
nonisolated struct ScanStore: Sendable {
    let root: URL

    /// The scans kept for the app, in Application Support.
    static let shared = ScanStore(
        root: URL.applicationSupportDirectory.appending(path: "Scans", directoryHint: .isDirectory)
    )

    /// Writes the photos and their description, and hands back the scan they make up.
    func save(_ shots: [ScanAngle: Shot], date: Date = .now) throws -> Scan {
        let taken = ScanAngle.allCases.compactMap { angle in
            shots[angle].map { (angle: angle, shot: $0) }
        }
        let scan = Scan(date: date, photos: taken.map { ScanPhoto(angle: $0.angle, quality: $0.shot.quality) })
        let folder = folder(for: scan)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            // The photos are personal: they stay unreadable while the phone is locked.
            let options: Data.WritingOptions = [.atomic, .completeFileProtection]
            for item in taken {
                try item.shot.jpeg.write(to: photoURL(item.angle, in: scan), options: options)
            }
            try JSONEncoder().encode(scan).write(to: folder.appending(path: Self.descriptionName), options: options)
        } catch {
            // Half a scan is worse than none.
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return scan
    }

    /// Every saved scan, oldest first.
    func all() -> [Scan] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders
            .compactMap(Self.description(in:))
            .sorted { $0.date < $1.date }
    }

    /// One saved scan, as it is on disk now.
    func scan(_ id: UUID) -> Scan? {
        Self.description(in: root.appending(path: id.uuidString, directoryHint: .isDirectory))
    }

    /// Notes where a scan's 3D model stands. Its photos are left as they are.
    func setModel(_ record: ScanModelRecord?, for id: UUID) throws {
        guard var scan = scan(id) else { return }
        scan.model = record
        try JSONEncoder().encode(scan).write(
            to: folder(for: scan).appending(path: Self.descriptionName),
            options: [.atomic, .completeFileProtection]
        )
    }

    /// Where a scan's 3D model is kept once it has been built.
    func modelURL(for scan: Scan) -> URL {
        folder(for: scan).appending(path: "model.usdz")
    }

    /// Where the tidied portrait of the front, which a model is built from, is kept, once
    /// there is one.
    func portraitURL(for scan: Scan) -> URL {
        portraitURL(.front, for: scan)
    }

    /// Where the tidied picture of one view of the head is kept, once it has been drawn.
    func portraitURL(_ view: ScanAngle, for scan: Scan) -> URL {
        folder(for: scan).appending(path: view == .front ? "portrait.jpg" : "portrait-\(view.rawValue).jpg")
    }

    /// Where a debug build notes how long the scan's newest model took to build.
    func timingURL(for scan: Scan) -> URL {
        folder(for: scan).appending(path: "timing.txt")
    }

    /// The tidied pictures that were drawn for this scan, sized for the screen, the front
    /// first.
    func portraits(of scan: Scan, maxPixel: Int = 900) -> [(view: ScanAngle, image: UIImage)] {
        ScanAngle.drawnViews.compactMap { view in
            guard let source = CGImageSourceCreateWithURL(portraitURL(view, for: scan) as CFURL, nil),
                  let image = ShotProcessor.thumbnail(source, maxPixel: maxPixel) else { return nil }
            return (view, UIImage(cgImage: image))
        }
    }

    /// The first scan, which every later one is compared against.
    var baseline: Scan? {
        all().first
    }

    func photoURL(_ angle: ScanAngle, in scan: Scan) -> URL {
        folder(for: scan).appending(path: "\(angle.rawValue).jpg")
    }

    /// A photo sized for the screen: at most `maxPixel` on its long side.
    func image(_ angle: ScanAngle, in scan: Scan, maxPixel: Int = 900) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(photoURL(angle, in: scan) as CFURL, nil),
              let image = ShotProcessor.thumbnail(source, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: image)
    }

    func clear() {
        try? FileManager.default.removeItem(at: root)
    }

    /// Removes one scan: its photos, its portraits and its 3D model.
    func delete(_ scan: Scan) {
        try? FileManager.default.removeItem(at: folder(for: scan))
    }

    private static let descriptionName = "scan.json"

    private static func description(in folder: URL) -> Scan? {
        guard let data = try? Data(contentsOf: folder.appending(path: descriptionName)) else { return nil }
        return try? JSONDecoder().decode(Scan.self, from: data)
    }

    private func folder(for scan: Scan) -> URL {
        root.appending(path: scan.id.uuidString, directoryHint: .isDirectory)
    }
}
