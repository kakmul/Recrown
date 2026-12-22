import UIKit
import XCTest
@testable import Recrown

/// The way a release build reaches the picture and model services: through Recrown's server,
/// with the App Store's record of the app and no API key. Nothing here reaches the network.
@MainActor
final class ScanRelayTests: XCTestCase {
    private let base = URL(string: "https://example.test/api")!

    func testThePortraitGoesThroughTheServerWithTheAppsRecord() async throws {
        let sent = Sent()
        let picture = Data("a portrait".utf8)
        let client = RelayPortraitClient(baseURL: base, transport: ScanRelay.transport(record: { "signed-record" }) { request in
            sent.add(request)
            return Self.answer(200, #"{"data":[{"b64_json":"\#(picture.base64EncodedString())"}]}"#)
        })

        let portrait = try await client.portrait(of: .left, from: [Data([1]), Data([2])])

        XCTAssertEqual(portrait, picture)
        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://example.test/api/portraits")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer signed-record")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["view"] as? String, "left")
        XCTAssertEqual(body["photos"] as? [String], ["AQ==", "Ag=="])
        XCTAssertEqual(body.count, 2, "The words and settings are the server's to choose.")
    }

    func testTheModelServiceGoesThroughTheServerToo() async throws {
        let sent = Sent()
        let service = ScanRelay.modelService(at: base, transport: ScanRelay.transport(record: { "signed-record" }) { request in
            sent.add(request)
            return Self.answer(200, #"{"code":0,"data":{"task_id":"t","status":"running","progress":50}}"#)
        })

        _ = try await service.job("task-1")

        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://example.test/api/tripo/tasks/task-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer signed-record")
    }

    func testARefusalIsShownInTheServersWords() async throws {
        let words = "Try again tomorrow."
        let portraits = RelayPortraitClient(baseURL: base) { _ in
            Self.answer(403, #"{"error":{"message":"\#(words)"}}"#)
        }
        do {
            _ = try await portraits.portrait(of: .front, from: [Data([1])])
            XCTFail("A refusal should be thrown.")
        } catch {
            XCTAssertEqual(error as? PortraitServiceError, .refused(words))
        }

        let models = ScanRelay.modelService(at: base) { _ in Self.answer(403, #"{"code":-1,"message":"\#(words)"}"#) }
        do {
            _ = try await models.job("task-1")
            XCTFail("A refusal should be thrown.")
        } catch {
            XCTAssertEqual(error as? ModelServiceError, .refused(words))
        }
    }

    func testPhotosAreOnlyMadeSmallerWhenTheyDontFit() throws {
        let photo = Self.noisyPhoto(width: 1536, height: 2048)
        let four = Array(repeating: photo, count: 4)
        XCTAssertGreaterThan(photo.count * 4, RelayPortraitClient.mostBytes, "The photos have to be too large for this test.")

        let fitted = RelayPortraitClient.fitting(four)

        XCTAssertEqual(fitted.count, 4)
        XCTAssertLessThanOrEqual(fitted.reduce(0) { $0 + $1.count }, RelayPortraitClient.mostBytes)
        for data in fitted {
            let image = try XCTUnwrap(UIImage(data: data))
            XCTAssertEqual(image.size.width / image.size.height, 0.75, accuracy: 0.01)
        }
        XCTAssertEqual(RelayPortraitClient.fitting([photo], within: photo.count), [photo])
    }

    func testABuildWithNoServerBuildsNoModels() {
        XCTAssertNil(ScanRelay.baseURL(host: nil))
        XCTAssertNil(ScanRelay.baseURL(host: " "))
        XCTAssertEqual(ScanRelay.baseURL(host: "example.test"), base)
    }

    func testThisBuildNamesTheServer() {
        XCTAssertNotNil(ScanRelay.baseURL)
    }

    func testThePersonIsToldAboutTheServer() {
        let builder = HeadModelBuilder(
            service: ScanRelay.modelService(at: base),
            portraits: RelayPortraitClient(baseURL: base)
        )
        XCTAssertEqual(builder.disclosure?.contains("OpenAI"), true)
        XCTAssertEqual(builder.disclosure?.contains("Tripo"), true)
        XCTAssertEqual(builder.disclosure?.contains("Recrown’s server"), true)
    }

    /// The server holds its own copy of the words the picture model is asked with.
    func testTheServerAsksInTheSameWords() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "web/lib/relay/prompts.ts")
        let server = try String(contentsOf: file, encoding: .utf8)
        for view in ScanAngle.drawnViews {
            XCTAssertTrue(server.contains("`" + OpenAIPortraitClient.prompt(for: view) + "`"), "\(view)")
        }
    }

    // MARK: - Helpers

    /// A photo full of detail, which is what makes a JPEG large.
    private static func noisyPhoto(width: Int, height: Int) -> Data {
        var generator = SystemRandomNumberGenerator()
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for index in stride(from: 0, to: pixels.count, by: 8) {
            let word = generator.next()
            for byte in 0..<8 where index + byte < pixels.count {
                pixels[index + byte] = UInt8(truncatingIfNeeded: word >> (byte * 8))
            }
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let image = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.85)!
    }

    nonisolated private static func answer(_ status: Int, _ body: String) -> (Data, URLResponse) {
        (Data(body.utf8), HTTPURLResponse(url: URL(string: "https://example.test")!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }

    nonisolated private final class Sent: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [URLRequest] = []

        var requests: [URLRequest] { lock.withLock { all } }
        func add(_ request: URLRequest) { lock.withLock { all.append(request) } }
    }
}
