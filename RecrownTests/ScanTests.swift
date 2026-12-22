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

    func testEachDrawnViewStartsFromItsOwnPhotoAndFitsThePictureService() {
        XCTAssertEqual(ScanAngle.drawnViews, [.front, .left, .right, .back])
        for view in ScanAngle.drawnViews {
            XCTAssertEqual(view.references.first, view, "\(view) is drawn from its own photo first.")
            XCTAssertTrue(view.references.contains(.top), "\(view) has the photo from above to go by.")
            XCTAssertLessThanOrEqual(view.references.count, OpenAIPortraitClient.maxImages)
            XCTAssertEqual(Set(view.references).count, view.references.count)
        }
        // Between them the drawings use every photo of the scan.
        XCTAssertEqual(Set(ScanAngle.drawnViews.flatMap(\.references)), Set(ScanAngle.allCases))
    }

    func testTheSummaryShowsTheDrawnPortraitsAndNotThePhotos() {
        // A build that draws portraits and makes a model shows the four portraits.
        XCTAssertEqual(
            SummaryPictures.shown(tidiesPhotos: true, buildsModel: true),
            .portraits([.front, .left, .right, .back])
        )
        // One that draws a single portrait has it on the model card already.
        XCTAssertEqual(SummaryPictures.shown(tidiesPhotos: true, buildsModel: false), SummaryPictures.none)
        // Only a build that draws nothing falls back on the photos.
        XCTAssertEqual(SummaryPictures.shown(tidiesPhotos: false, buildsModel: true), .photos)
        XCTAssertEqual(SummaryPictures.shown(tidiesPhotos: false, buildsModel: false), .photos)
    }

    func testAPortraitThatWasNotDrawnLeavesNoEmptyTile() {
        let views = ScanAngle.drawnViews
        // While they are being drawn, and before the phone has been looked through, each
        // has its place.
        XCTAssertEqual(SummaryPictures.tiles(of: views, drawn: [], isDrawing: true, hasLooked: true), views)
        XCTAssertEqual(SummaryPictures.tiles(of: views, drawn: [], isDrawing: false, hasLooked: false), views)
        // Afterwards only the ones that exist are shown, in their order.
        XCTAssertEqual(
            SummaryPictures.tiles(of: views, drawn: [.back, .front, .left], isDrawing: false, hasLooked: true),
            [.front, .left, .back]
        )
        XCTAssertEqual(SummaryPictures.tiles(of: views, drawn: [], isDrawing: false, hasLooked: true), [])
    }

    func testModelRecordIsKeptWithTheScan() throws {
        let scan = try store.save(try Self.shots())
        XCTAssertNil(store.scan(scan.id)?.model)

        let record = ScanModelRecord(jobID: "job-1", state: .building)
        try store.setModel(record, for: scan.id)

        XCTAssertEqual(store.scan(scan.id)?.model, record)
        XCTAssertEqual(store.scan(scan.id)?.photos, scan.photos)
        XCTAssertEqual(store.modelURL(for: scan).lastPathComponent, "model.usdz")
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
