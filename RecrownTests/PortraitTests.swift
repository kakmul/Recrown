import UIKit
import XCTest
@testable import Recrown

/// The picture clients against canned answers, and the studio with a stand-in service.
/// Nothing here reaches the network.
@MainActor
final class PortraitTests: XCTestCase {
    private var store: ScanStore!
    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "PortraitTests-\(UUID().uuidString)"))
        suite = "PortraitTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() async throws {
        store.clear()
        defaults.removePersistentDomain(forName: suite)
    }

    // MARK: - OpenAI client

    func testThePhotosGoInAndOneTransparentPictureComesBack() async throws {
        let sent = Sent()
        let picture = Data("a portrait".utf8)
        let client = OpenAIPortraitClient(apiKey: "test-key") { request in
            sent.add(request)
            return Self.answer(200, #"{"created":1,"data":[{"b64_json":"\#(picture.base64EncodedString())"}]}"#)
        }

        let portrait = try await client.portrait(.clear, from: [Data([1]), Data("RIFF".utf8)])

        XCTAssertEqual(portrait, picture)
        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/images/edits")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        let body = try Self.body(of: request)
        XCTAssertEqual(body["model"] as? String, "gpt-image-2.6-sunburst")
        XCTAssertEqual(body["images"] as? [[String: String]], [
            ["image_url": "data:image/jpeg;base64,AQ=="],
            ["image_url": "data:image/webp;base64,UklGRg=="],
        ])
        XCTAssertEqual(body["background"] as? String, "transparent")
        XCTAssertEqual(body["output_format"] as? String, "webp", "A JPEG has no transparent background.")
        XCTAssertEqual(body["size"] as? String, "1024x1536")
        XCTAssertEqual(body["quality"] as? String, "high")
        XCTAssertEqual(body["n"] as? Int, 1)

        _ = try await client.portrait(.clearTop, from: [Data([1])])
        let small = try Self.body(of: try XCTUnwrap(sent.requests.last))
        XCTAssertEqual(small["quality"] as? String, "medium", "The small views are drawn for less.")
        XCTAssertEqual(small["background"] as? String, "transparent")
    }

    func testTheWordsKeepThePersonAsTheyAre() {
        let clear = OpenAIPortraitClient.prompt(for: .clear)
        XCTAssertTrue(clear.contains("Keep the person exactly as they are"))
        XCTAssertTrue(clear.contains("do not add hair"))
        XCTAssertTrue(clear.contains("fully transparent"))
        let fuller = OpenAIPortraitClient.prompt(for: .fuller)
        XCTAssertTrue(fuller.contains("with one change: the person's hair is fuller"))
        XCTAssertTrue(fuller.contains("Keep everything else exactly as it is"))
        XCTAssertTrue(fuller.contains("fully transparent"))
        for look in ScanAngle.allCases.compactMap(PortraitLook.view) {
            let words = OpenAIPortraitClient.prompt(for: look)
            XCTAssertTrue(words.contains("exactly as "), "\(look)")
            XCTAssertTrue(words.contains("do not add, thicken or tidy hair"), "\(look)")
            XCTAssertTrue(words.contains("fully transparent"), "\(look)")
        }
        // A photo taken at a slant is put right, not copied.
        for look in [PortraitLook.clearLeft, .clearRight, .clearTop] {
            XCTAssertTrue(OpenAIPortraitClient.prompt(for: look).contains("Do not copy the pose, the tilt of the head or the camera angle"), "\(look)")
        }
    }

    func testPictureErrorsAreToldApart() {
        func error(_ status: Int, _ body: String) -> PortraitServiceError {
            OpenAIPortraitClient.error(for: status, Data(body.utf8))
        }
        XCTAssertEqual(error(401, #"{"error":{"message":"Incorrect API key","code":"invalid_api_key"}}"#), .keyRefused)
        XCTAssertEqual(error(429, #"{"error":{"message":"No credit","code":"credit_balance_exhausted"}}"#), .outOfCredit)
        XCTAssertEqual(error(429, #"{"error":{"message":"Limit","code":"project_spend_limit_exceeded"}}"#), .outOfCredit)
        XCTAssertEqual(error(429, #"{"error":{"message":"Slow down","code":"rate_limit_exceeded"}}"#), .busy)
        XCTAssertEqual(error(503, "{}"), .unreachable)
        XCTAssertEqual(error(400, #"{"error":{"message":"Bad image","code":null}}"#), .refused("Bad image"))
        XCTAssertThrowsError(try OpenAIPortraitClient.picture(from: Data(#"{"data":[]}"#.utf8)))
        XCTAssertThrowsError(try OpenAIPortraitClient.picture(from: Data(#"{"data":[{"b64_json":"***"}]}"#.utf8)))
    }

    // MARK: - By way of the server

    func testTheServerGetsTheAppsRecordAndNoWords() async throws {
        let sent = Sent()
        let base = try XCTUnwrap(PortraitRelay.baseURL(host: "example.test"))
        let client = RelayPortraitClient(baseURL: base, transport: PortraitRelay.transport(record: { "signed-record" }) { request in
            sent.add(request)
            return Self.answer(200, #"{"data":[{"b64_json":"AQ=="}]}"#)
        })

        _ = try await client.portrait(.fuller, from: [Data([1])])

        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://example.test/api/portraits")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer signed-record")
        let body = try Self.body(of: request)
        XCTAssertEqual(body["view"] as? String, "fuller")
        XCTAssertEqual(body["photos"] as? [String], ["AQ=="])
        XCTAssertEqual(body.count, 2, "The words and settings are the server's to choose.")
    }

    func testThisBuildNamesTheServer() {
        XCTAssertNotNil(PortraitRelay.baseURL)
        XCTAssertNil(PortraitRelay.baseURL(host: " "))
        XCTAssertNil(PortraitRelay.baseURL(host: nil))
    }

    func testTheServerAsksInTheSameWords() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "web/lib/relay/prompts.ts")
        let server = try String(contentsOf: file, encoding: .utf8)
        for look in PortraitLook.allCases {
            XCTAssertTrue(server.contains("`" + OpenAIPortraitClient.prompt(for: look) + "`"), "\(look)")
        }
    }

    // MARK: - Studio

    func testNothingIsSentBeforeThePersonAgrees() async throws {
        let scan = try Self.save(in: store)
        let service = StandIn()
        let studio = PortraitStudio(service: service, defaults: defaults)

        await studio.prepare(scan, in: store)?.value
        XCTAssertEqual(service.asked, [])
        XCTAssertNil(studio.pictures(of: scan).clear)
        XCTAssertEqual(studio.status(of: scan), .idle)

        studio.agree()
        await studio.prepare(scan, in: store)?.value
        XCTAssertEqual(Set(service.asked), Set(PortraitLook.allCases))
        XCTAssertEqual(service.asked.count, PortraitLook.allCases.count)
    }

    func testEachOtherViewIsDrawnFromItsOwnPhotoFirst() async throws {
        let scan = try Self.save(in: store)
        let service = StandIn()
        let studio = PortraitStudio(service: service, defaults: defaults)
        studio.agree()

        await studio.prepare(scan, in: store)?.value

        for angle in [ScanAngle.left, .right, .top, .back] {
            let look = try XCTUnwrap(PortraitLook.view(angle))
            XCTAssertEqual(service.given[look]?.first, try Data(contentsOf: store.photoURL(angle, in: scan)), "\(angle)")
            XCTAssertNotNil(studio.pictures(of: scan).views[angle], "\(angle)")
        }
        XCTAssertNil(PortraitLook.view(.front), "The front is the clear portrait.")
    }

    func testAViewThatFailsLeavesThePortraitsAndIsTriedAtTheNextLaunch() async throws {
        let scan = try Self.save(in: store)
        let first = PortraitStudio(service: StandIn(failing: .clearTop), defaults: defaults)
        first.agree()
        await first.prepare(scan, in: store)?.value
        XCTAssertEqual(first.status(of: scan), .idle)
        XCTAssertNotNil(first.pictures(of: scan).fuller)
        XCTAssertNil(first.pictures(of: scan).views[.top])
        XCTAssertNotNil(first.pictures(of: scan).views[.back])
        XCTAssertNil(first.prepare(scan, in: store))

        let service = StandIn()
        let second = PortraitStudio(service: service, defaults: defaults)
        await second.prepare(scan, in: store)?.value
        XCTAssertEqual(service.asked, [.clearTop], "What is there isn't paid for twice.")
        XCTAssertNotNil(second.pictures(of: scan).views[.top])
    }

    func testOnlyAFirstScanSaysThatPhotosAreSent() throws {
        let studio = PortraitStudio(service: StandIn(), defaults: defaults)
        XCTAssertTrue(studio.drawsNextScan(in: store))
        _ = try Self.save(in: store)
        XCTAssertFalse(studio.drawsNextScan(in: store))
        XCTAssertTrue(studio.drawsNextScan(in: store, replacingBaseline: true))
        XCTAssertFalse(PortraitStudio(service: nil).drawsNextScan(in: store))
    }

    func testTheAgreementNamesWhoGetsThePhotos() {
        for agreement in [ScanAgreement(sendsPhotos: true), ScanAgreement(sendsPhotos: true, keepsCopy: true)] {
            let words = String(PortraitAgreement.words(for: agreement).characters)
            XCTAssertTrue(words.contains("By tapping Start scan, you agree"))
            XCTAssertTrue(words.contains("OpenAI, an outside AI service"))
            XCTAssertTrue(words.contains("fuller hair"))
            XCTAssertTrue(words.hasSuffix("Privacy policy"))
        }
    }

    func testTheFullerPortraitIsDrawnFromTheClearOne() async throws {
        let scan = try Self.save(in: store)
        let service = StandIn()
        let studio = PortraitStudio(service: service, defaults: defaults)
        studio.agree()

        await studio.prepare(scan, in: store)?.value

        XCTAssertEqual(service.given[.clear], try [ScanAngle.front, .left, .right, .top].map {
            try Data(contentsOf: store.photoURL($0, in: scan))
        })
        XCTAssertEqual(service.given[.fuller], [StandIn.cutout])
        XCTAssertNotNil(studio.pictures(of: scan).clear)
        XCTAssertNotNil(studio.pictures(of: scan).fuller)
        XCTAssertEqual(studio.status(of: scan), .idle)
    }

    func testAPortraitIsDrawnAndPaidForOnce() async throws {
        let scan = try Self.save(in: store)
        let first = PortraitStudio(service: StandIn(), defaults: defaults)
        first.agree()
        await first.prepare(scan, in: store)?.value
        XCTAssertNil(first.prepare(scan, in: store))

        // The next launch reads them, and the agreement, from the phone.
        let service = StandIn()
        let second = PortraitStudio(service: service, defaults: defaults)
        XCTAssertTrue(second.hasAgreed)
        await second.prepare(scan, in: store)?.value
        XCTAssertEqual(service.asked, [])
        XCTAssertNotNil(second.pictures(of: scan).fuller)
    }

    func testOnlyTheFirstScanGetsPortraits() async throws {
        let first = try Self.save(in: store, date: .now.addingTimeInterval(-90_000))
        let later = try Self.save(in: store)
        let service = StandIn()
        let studio = PortraitStudio(service: service, defaults: defaults)
        studio.agree()

        XCTAssertTrue(studio.covers(first, in: store))
        XCTAssertFalse(studio.covers(later, in: store))
        XCTAssertNil(studio.prepare(later, in: store))
        XCTAssertEqual(service.asked, [])
    }

    func testAFailureKeepsWhatWasDrawnAndIsOnlyTriedAgainWhenAsked() async throws {
        let scan = try Self.save(in: store)
        let service = StandIn(failing: .fuller)
        let studio = PortraitStudio(service: service, defaults: defaults)
        studio.agree()

        await studio.prepare(scan, in: store)?.value
        XCTAssertNotNil(studio.pictures(of: scan).clear)
        XCTAssertNil(studio.pictures(of: scan).fuller)
        guard case .failed = studio.status(of: scan) else { return XCTFail("The failure should be told.") }
        XCTAssertNil(studio.prepare(scan, in: store))

        service.recover()
        await studio.prepare(scan, in: store, again: true)?.value
        XCTAssertEqual(service.asked.filter(\.isLarge), [.clear, .fuller, .fuller], "The clear portrait isn't paid for twice.")
        XCTAssertEqual(service.asked.count, PortraitLook.allCases.count + 1)
        XCTAssertNotNil(studio.pictures(of: scan).fuller)
        XCTAssertEqual(studio.status(of: scan), .idle)
    }

    func testAPictureWithABackgroundIsNotUsed() async throws {
        let scan = try Self.save(in: store)
        let studio = PortraitStudio(service: StandIn(picture: ScanSamples.jpeg(for: .front)), defaults: defaults)
        studio.agree()
        await studio.prepare(scan, in: store)?.value
        XCTAssertNil(studio.pictures(of: scan).clear)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.portraitURL(.clear, of: scan).path))
        guard case .failed = studio.status(of: scan) else { return XCTFail("The failure should be told.") }
    }

    func testStartingOverForgetsTheAgreementAndThePictures() async throws {
        let scan = try Self.save(in: store)
        let studio = PortraitStudio(service: StandIn(), defaults: defaults)
        studio.agree()
        await studio.prepare(scan, in: store)?.value
        studio.reset()
        XCTAssertFalse(studio.hasAgreed)
        XCTAssertNil(studio.pictures(of: scan).clear)
        XCTAssertFalse(PortraitStudio(service: StandIn(), defaults: defaults).hasAgreed)
    }

    func testABuildWithNoServiceSaysNothingAboutPortraits() throws {
        let scan = try Self.save(in: store)
        let studio = PortraitStudio(service: nil, defaults: defaults)
        XCTAssertFalse(studio.covers(scan, in: store))
        XCTAssertNil(studio.prepare(scan, in: store))
    }

    // MARK: - Finding the head

    func testTheHeadIsFoundOnTheOutline() throws {
        let cutout = try XCTUnwrap(PortraitCutout(StandIn.cutout))
        XCTAssertEqual(cutout.frame.center, 0.5, accuracy: 0.02)
        XCTAssertEqual(cutout.frame.top, 0.1, accuracy: 0.02)
        // The drawn head is 560 of 1024 across: 560 × 1.36 of 1536 high.
        XCTAssertEqual(cutout.frame.height, 0.496, accuracy: 0.03)
        let brow = cutout.edges(at: 0.35)
        XCTAssertEqual(brow.right - brow.left, 560.0 / 1024, accuracy: 0.03)
    }

    func testTheHeadIsFoundWithLongHairOverTheNeck() throws {
        let cutout = try XCTUnwrap(PortraitCutout(StandIn.drawing(hasNeck: false)))
        XCTAssertEqual(cutout.frame.center, 0.5, accuracy: 0.02)
        XCTAssertTrue((0.4...0.64).contains(cutout.frame.height), "\(cutout.frame.height)")
    }

    func testThePictureIsPlacedWithItsHeadInTheMiddle() throws {
        let cutout = try XCTUnwrap(PortraitCutout(StandIn.cutout))
        let place = HeadPlace(width: 390, height: 300)
        let picture = PortraitPicture.picture(of: cutout, in: place)
        let top = picture.minY + cutout.frame.top * picture.height
        let chin = top + cutout.frame.height * picture.height
        XCTAssertEqual((top + chin) / 2, 150, accuracy: 0.5)
        XCTAssertEqual(chin - top, 300 * HeadPlace.unit, accuracy: 0.5)
        XCTAssertEqual(picture.midX, 195, accuracy: 8)
    }

    func testEveryTileIsFilledAndShowsTheWholeHead() throws {
        let cutout = try XCTUnwrap(PortraitCutout(StandIn.cutout))
        let size = CGSize(width: 90, height: 120)
        for angle in [ScanAngle.front, .left, .right, .back] {
            let place = ScanPictureView.place(of: cutout, angle: angle, in: size)
            XCTAssertLessThanOrEqual(place.minX, 0.01, "\(angle)")
            XCTAssertGreaterThanOrEqual(place.maxX, size.width - 0.01, "\(angle)")
            XCTAssertGreaterThanOrEqual(place.maxY, size.height - 0.01, "\(angle)")
            let hair = place.minY + cutout.frame.top * place.height
            XCTAssertTrue((0...size.height * 0.2).contains(hair), "\(angle): \(hair)")
            XCTAssertLessThan(hair + cutout.frame.height * place.height, size.height * 0.9, "\(angle)")
        }

        // From above, all that was drawn is in the tile, in the middle.
        let top = ScanPictureView.place(of: cutout, angle: .top, in: size)
        let drawn = CGRect(
            x: top.minX + cutout.bounds.minX * top.width,
            y: top.minY + cutout.bounds.minY * top.height,
            width: cutout.bounds.width * top.width,
            height: cutout.bounds.height * top.height
        )
        XCTAssertTrue(CGRect(origin: .zero, size: size).contains(drawn), "\(drawn)")
        XCTAssertEqual(drawn.midX, 45, accuracy: 0.5)
        XCTAssertEqual(drawn.midY, 60, accuracy: 0.5)
    }

    func testThePagesWaitForAPictureThatIsThereAndNotForOneThatIsNot() async throws {
        let scan = try Self.save(in: store)
        let first = PortraitStudio(service: StandIn(failing: .clearTop), defaults: defaults)
        XCTAssertFalse(first.isFetching(.front, of: scan, in: store), "Nothing was drawn yet, so the photo is shown.")
        first.agree()
        await first.prepare(scan, in: store)?.value

        let second = PortraitStudio(service: StandIn(failing: .clearTop), defaults: defaults)
        XCTAssertTrue(second.isFetching(.front, of: scan, in: store))
        XCTAssertTrue(second.isFetching(.back, of: scan, in: store))
        XCTAssertFalse(second.isFetching(.top, of: scan, in: store))
        await second.prepare(scan, in: store)?.value
        for angle in ScanAngle.allCases {
            XCTAssertFalse(second.isFetching(angle, of: scan, in: store), "\(angle)")
            XCTAssertEqual(second.picture(angle, of: scan) == nil, angle == .top, "\(angle)")
        }
    }

    func testAPhotoIsNotACutout() {
        XCTAssertNil(PortraitCutout(ScanSamples.jpeg(for: .front)))
        XCTAssertNil(PortraitCutout(Data("not a picture".utf8)))
    }

    // MARK: - Helpers

    private static func save(in store: ScanStore, date: Date = .now) throws -> Scan {
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = try XCTUnwrap(ShotProcessor.make(from: ScanSamples.jpeg(for: angle, strokes: 40)))
        }
        return try store.save(shots, date: date)
    }

    private static func body(of request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
    }

    private nonisolated static func answer(_ status: Int, _ body: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://example.test")!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }

    private nonisolated final class Sent: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [URLRequest] = []

        var requests: [URLRequest] { lock.withLock { all } }
        func add(_ request: URLRequest) { lock.withLock { all.append(request) } }
    }
}

/// A picture service that hands back a drawn cutout and notes what it was given.
private nonisolated final class StandIn: PortraitService, @unchecked Sendable {
    static let cutout = drawing(hasNeck: true)

    private let lock = NSLock()
    private let picture: Data
    private var failing: PortraitLook?
    private var looks: [PortraitLook] = []
    private var sources: [PortraitLook: [Data]] = [:]

    init(picture: Data = cutout, failing: PortraitLook? = nil) {
        self.picture = picture
        self.failing = failing
    }

    var asked: [PortraitLook] { lock.withLock { looks } }
    var given: [PortraitLook: [Data]] { lock.withLock { sources } }
    func recover() { lock.withLock { failing = nil } }

    func portrait(_ look: PortraitLook, from pictures: [Data]) async throws -> Data {
        let fails = lock.withLock {
            looks.append(look)
            sources[look] = pictures
            return failing == look
        }
        if fails { throw PortraitServiceError.unreachable }
        return picture
    }

    /// A head and shoulders in flat color on a clear picture.
    static func drawing(hasNeck: Bool) -> Data {
        let size = CGSize(width: 1024, height: 1536)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
            UIColor.brown.setFill()
            UIBezierPath(ovalIn: CGRect(x: 232, y: 154, width: 560, height: 762)).fill()
            if hasNeck {
                UIBezierPath(rect: CGRect(x: 372, y: 700, width: 280, height: 400)).fill()
            } else {
                UIBezierPath(rect: CGRect(x: 232, y: 500, width: 560, height: 600)).fill()
            }
            UIBezierPath(roundedRect: CGRect(x: 40, y: 1040, width: 944, height: 700), cornerRadius: 180).fill()
        }
    }
}
