#if DEBUG
import UIKit

/// Stand-in photos for development: the simulator has no camera, and previews need a scan
/// to show. Each is a drawing, labeled as a sample, never a picture of anyone.
enum ScanSamples {
    /// A drawn stand-in for one view of a scan.
    static func jpeg(for angle: ScanAngle, strokes: Int = 900, note: String? = nil) -> Data {
        let size = CGSize(width: 900, height: 1200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let canvas = context.cgContext
            UIColor(red: 0.13, green: 0.19, blue: 0.18, alpha: 1).setFill()
            canvas.fill(CGRect(origin: .zero, size: size))

            // The head, as the same outline the camera shows, filled in.
            let outline = HeadGuide(angle: angle).path(in: CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20))
            canvas.addPath(outline.cgPath)
            UIColor(red: 0.80, green: 0.66, blue: 0.56, alpha: 1).setFill()
            canvas.fillPath()

            // Fine strokes for hair, so the picture has detail for the photo check to find.
            var seed: UInt64 = 0x5EED + UInt64(angle.number)
            func next() -> CGFloat {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return CGFloat(seed >> 40) / CGFloat(1 << 24)
            }
            canvas.setLineWidth(5)
            for _ in 0..<strokes {
                let x = 150 + next() * 600
                let y = 200 + next() * 420
                let shade = 0.10 + next() * 0.22
                UIColor(red: shade + 0.08, green: shade + 0.03, blue: shade, alpha: 0.9).setStroke()
                canvas.move(to: CGPoint(x: x, y: y))
                canvas.addLine(to: CGPoint(x: x + (next() - 0.5) * 30, y: y + 18 + next() * 34))
                canvas.strokePath()
            }

            let label = "Sample · \(note.map { "\($0) · " } ?? "")\(angle.title)" as NSString
            label.draw(
                at: CGPoint(x: 40, y: 40),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 44, weight: .semibold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.85),
                ]
            )
        }
        return image.jpegData(compressionQuality: 0.9) ?? Data()
    }

    /// A finished sample scan, saved in a temporary folder of its own.
    static func storedScan() -> (store: ScanStore, scan: Scan)? {
        let store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "SampleScans", directoryHint: .isDirectory))
        store.clear()
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = ShotProcessor.make(from: jpeg(for: angle))
        }
        guard let scan = try? store.save(shots) else { return nil }
        return (store, scan)
    }

    /// Several sample scans a month apart, the newest taken eight days ago, saved in a
    /// temporary folder of their own. Each drawing says which scan it belongs to, and the
    /// later ones are drawn with more strokes so that two of them differ when compared.
    static func storedLibrary(count: Int) -> ScanStore? {
        let store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "SampleLibrary", directoryHint: .isDirectory))
        store.clear()
        let calendar = Calendar.current
        let newest = calendar.date(byAdding: .day, value: -8, to: .now) ?? .now
        for index in 0..<count {
            let date = calendar.date(byAdding: .month, value: -(count - 1 - index), to: newest) ?? newest
            var shots: [ScanAngle: Shot] = [:]
            for angle in ScanAngle.allCases {
                shots[angle] = ShotProcessor.make(from: jpeg(for: angle, strokes: 500 + index * 450, note: "scan \(index + 1)"))
            }
            guard (try? store.save(shots, date: date)) != nil else { return nil }
        }
        return store
    }

    /// A routine log to go with the sample profile: most of the last nine weeks ticked
    /// off, some days half done or missed, the last week complete and today still open.
    static func routineLog() -> RoutineLog {
        var log = RoutineLog()
        let days = RoutineLog.lastDays(64)
        for (index, day) in days.enumerated() where index < days.count - 1 {
            // The week before today is complete; before that some days are half done
            // and a few are missed, so the heatmap shows all of its colors.
            let ago = days.count - 1 - index
            let isRecent = ago <= 7
            if isRecent || (ago % 11 != 0 && ago % 6 != 2) {
                log.toggle(.minoxidil, on: day)
            }
            if isRecent || (ago % 11 != 0 && ago % 5 != 3) {
                log.toggle(.supplements, on: day)
            }
        }
        return log
    }
}
#endif
