import UIKit
import XCTest
@testable import Recrown

/// The scan's photo pipeline and its storage, run against drawn pictures in a temporary folder.
@MainActor
final class ScanTests: XCTestCase {
    private var store: ScanStore!

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "ScanTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws {
        store.clear()
        store = nil
    }

    // MARK: - Photo check

    func testDetailedPictureHasNoIssue() throws {
        let shot = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.lines, gray: 0.6)))
        let quality = try XCTUnwrap(shot.quality)
        XCTAssertNil(quality.issue)
        XCTAssertGreaterThan(quality.sharpness, PhotoQuality.softBelow)
    }

    func testFeaturelessPictureIsSoft() throws {
        // A smooth ramp has contrast but nothing fine in it, like a badly blurred photo.
        let shot = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.ramp, gray: 0.6)))
        XCTAssertEqual(shot.quality?.issue, .soft)
    }

    func testUnderexposedPictureIsDark() throws {
        let shot = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.lines, gray: 0.05)))
        XCTAssertEqual(shot.quality?.issue, .dark)
    }

    func testBlownOutPictureIsBright() throws {
        let shot = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.flat, gray: 1)))
        XCTAssertEqual(shot.quality?.issue, .bright)
    }

    func testSavedPhotoIsUprightAndCapped() throws {
        let shot = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.lines, gray: 0.6, size: CGSize(width: 3000, height: 4000))))
        let saved = try XCTUnwrap(UIImage(data: shot.jpeg))
        XCTAssertEqual(saved.size, CGSize(width: 1536, height: 2048))
        XCTAssertLessThanOrEqual(max(shot.preview.size.width, shot.preview.size.height), CGFloat(ShotProcessor.previewPixels))
    }

    func testUnreadableDataMakesNoShot() {
        XCTAssertNil(ShotProcessor.make(from: Data("not a photo".utf8)))
    }

    // MARK: - Storage

    func testScanRoundTripsThroughTheStore() throws {
        let scan = try store.save(try Self.shots())

        XCTAssertEqual(scan.photos.map(\.angle), ScanAngle.allCases)
        XCTAssertEqual(store.all(), [scan])
        for angle in ScanAngle.allCases {
            XCTAssertTrue(FileManager.default.fileExists(atPath: store.photoURL(angle, in: scan).path))
            XCTAssertNotNil(store.image(angle, in: scan, maxPixel: 200))
        }
    }

    func testBaselineIsTheEarliestScan() throws {
        let shots = try Self.shots()
        let later = try store.save(shots, date: Date(timeIntervalSince1970: 2_000_000))
        let first = try store.save(shots, date: Date(timeIntervalSince1970: 1_000_000))

        XCTAssertEqual(store.all().map(\.id), [first.id, later.id])
        XCTAssertEqual(store.baseline?.id, first.id)
    }

    func testClearRemovesEveryScan() throws {
        _ = try store.save(try Self.shots())
        store.clear()
        XCTAssertTrue(store.all().isEmpty)
        XCTAssertNil(store.baseline)
    }

    func testFlaggedListsOnlyPhotosWithAnIssue() throws {
        var shots = try Self.shots()
        shots[.top] = try XCTUnwrap(ShotProcessor.make(from: Self.picture(.lines, gray: 0.05)))
        let scan = try store.save(shots)
        XCTAssertEqual(scan.flagged.map(\.angle), [.top])
    }

    // MARK: - Schedule

    func testNextScanFollowsTheCadence() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)))
        func day(_ cadence: ScanCadence) -> DateComponents {
            calendar.dateComponents([.year, .month, .day], from: cadence.nextScan(after: start, calendar: calendar))
        }
        XCTAssertEqual(day(.biweekly), DateComponents(year: 2027, month: 1, day: 4))
        XCTAssertEqual(day(.monthly), DateComponents(year: 2027, month: 1, day: 21))
        XCTAssertEqual(day(.quarterly), DateComponents(year: 2027, month: 3, day: 21))
    }

    func testAnglesRunFrontLeftRightTopBack() {
        XCTAssertEqual(ScanAngle.allCases, [.front, .left, .right, .top, .back])
        XCTAssertEqual(ScanAngle.allCases.map(\.number), [1, 2, 3, 4, 5])
        XCTAssertEqual(ScanAngle.front.next, .left)
        XCTAssertEqual(ScanAngle.top.next, .back)
        XCTAssertNil(ScanAngle.back.next)
        XCTAssertEqual(ScanAngle.allCases.filter(\.startsWithTimer), [.top, .back])
    }

    func testSideViewsHaveNoOutline() {
        XCTAssertEqual(ScanAngle.allCases.filter { !$0.showsOutline }, [.left, .right])
    }

    func testAScanStandsForItselfWithItsFrontPhoto() throws {
        XCTAssertEqual(try store.save(try Self.shots()).cover, .front)
        XCTAssertEqual(Scan(photos: [ScanPhoto(angle: .top), ScanPhoto(angle: .back)]).cover, .top)
    }

    func testAScanSavedByTheVersionWith3DModelsStillOpens() throws {
        let scan = try store.save(try Self.shots())
        let folder = store.photoURL(.front, in: scan).deletingLastPathComponent()
        let file = folder.appending(path: "scan.json")
        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        saved["model"] = ["jobID": "job-1", "state": "ready"]
        try JSONSerialization.data(withJSONObject: saved).write(to: file)
        // What that version kept next to the photos.
        try Data("model".utf8).write(to: folder.appending(path: "model.usdz"))

        let found = try XCTUnwrap(store.scan(scan.id))
        XCTAssertEqual(found.photos, scan.photos)
        XCTAssertNotNil(store.image(.front, in: found))

        // Deleting the scan leaves nothing of it behind.
        store.delete(found)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    }

    func testTheAppHasNo3DServiceAndSaysWhoGetsPhotos() {
        XCTAssertNil(Bundle.main.object(forInfoDictionaryKey: "TripoAPIKey"))
        // Said on every page that shows photos: where they are kept, and that the AI portrait
        // is what sends them to someone else.
        for inCloud in [false, true] {
            XCTAssertTrue(ScanStore.privacyNote(inCloud: inCloud).contains("Only those of your first scan are sent to OpenAI"))
        }
        XCTAssertEqual(ScanStore.storageNote(inCloud: false), "Your photos are stored on this iPhone.")
        XCTAssertEqual(ScanStore.storageNote(inCloud: true), "Your photos are stored on this iPhone and in Recrown’s cloud storage.")
    }

    // MARK: - Pictures

    private static func shots() throws -> [ScanAngle: Shot] {
        let shot = try XCTUnwrap(ShotProcessor.make(from: picture(.lines, gray: 0.6)))
        return Dictionary(uniqueKeysWithValues: ScanAngle.allCases.map { ($0, shot) })
    }

    private enum Kind {
        /// Crisp lines around the given gray, like a photo in focus.
        case lines
        /// A smooth ramp up to the given gray: contrast, but nothing sharp in it.
        case ramp
        /// The given gray and nothing else.
        case flat
    }

    private static func picture(_ kind: Kind, gray: CGFloat, size: CGSize = CGSize(width: 600, height: 800)) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let canvas = context.cgContext
            UIColor(white: gray, alpha: 1).setFill()
            canvas.fill(CGRect(origin: .zero, size: size))
            switch kind {
            case .lines:
                let spacing = size.width / 30
                canvas.setLineWidth(spacing / 2)
                UIColor(white: gray * 0.4, alpha: 1).setStroke()
                var x = -size.width
                while x < size.width {
                    canvas.move(to: CGPoint(x: x, y: 0))
                    canvas.addLine(to: CGPoint(x: x + size.width / 3, y: size.height))
                    canvas.strokePath()
                    x += spacing
                }
            case .ramp:
                let colors = [UIColor(white: gray * 0.25, alpha: 1).cgColor, UIColor(white: gray, alpha: 1).cgColor] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
                canvas.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            case .flat:
                break
            }
        }
        return image.jpegData(compressionQuality: 0.95)!
    }
}
