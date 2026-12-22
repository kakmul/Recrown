import XCTest
@testable import Recrown

/// The OpenAI picture client against canned answers, and the model builder with a stand-in
/// picture service in front of the model service. Nothing here reaches the network.
@MainActor
final class PortraitTests: XCTestCase {
    private var store: ScanStore!

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "PortraitTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws {
        store.clear()
        store = nil
    }

    // MARK: - OpenAI client

    func testThePhotosGoInAsReferencesAndOnePictureComesBack() async throws {
        let sent = Sent()
        let picture = Data("a portrait".utf8)
        let client = OpenAIPortraitClient(apiKey: "test-key") { request in
            sent.add(request)
            return Self.answer(200, #"{"created":1,"data":[{"b64_json":"\#(picture.base64EncodedString())"}],"output_format":"jpeg"}"#)
        }

        let portrait = try await client.portrait(of: .front, from: [Data([1]), Data([2])])

        XCTAssertEqual(portrait, picture)
        let request = try XCTUnwrap(sent.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/images/edits")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, "gpt-image-2.6-sunburst")
        XCTAssertEqual(body["images"] as? [[String: String]], [
            ["image_url": "data:image/jpeg;base64,AQ=="],
            ["image_url": "data:image/jpeg;base64,Ag=="],
        ])
        XCTAssertEqual(body["size"] as? String, "1024x1536")
        XCTAssertEqual(body["output_format"] as? String, "jpeg")
        XCTAssertEqual(body["n"] as? Int, 1)
        // The request has to say that the person is left as they are.
        let prompt = try XCTUnwrap(body["prompt"] as? String)
        XCTAssertTrue(prompt.contains("Keep the person exactly as they are"))
        XCTAssertTrue(prompt.contains("do not add hair"))
    }

    func testEachViewIsAskedForInItsOwnWords() async throws {
        func prompt(_ view: ScanAngle) async throws -> String {
            let sent = Sent()
            let client = OpenAIPortraitClient(apiKey: "test-key") { request in
                sent.add(request)
                return Self.answer(200, #"{"data":[{"b64_json":"AQ=="}]}"#)
            }
            _ = try await client.portrait(of: view, from: [Data([1])])
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(sent.requests.first?.httpBody)) as? [String: Any])
            return try XCTUnwrap(body["prompt"] as? String)
        }

        let left = try await prompt(.left)
        XCTAssertTrue(left.contains("strict profile"))
        XCTAssertTrue(left.contains("the same edge of the picture as in the first photo"), "A side keeps the way its photo faces.")
        XCTAssertTrue(left.contains("do not mirror the person"))
        XCTAssertTrue(left.contains("do not add, thicken or tidy hair"))
        let right = try await prompt(.right)
        XCTAssertEqual(left, right)

        let back = try await prompt(.back)
        XCTAssertTrue(back.contains("from directly behind"))
        XCTAssertTrue(back.contains("no part of the face showing"))
        XCTAssertTrue(back.contains("do not add, thicken or tidy hair"))

        let front = try await prompt(.front)
        XCTAssertTrue(front.contains("facing the camera straight on"))
        XCTAssertEqual(Set([front, left, back]).count, 3)
    }

    func testAFaceTurnedFarEnoughCountsAsASide() {
        XCTAssertEqual(PortraitFacing.facing(yaw: -1.5), .leftEdge)
        XCTAssertEqual(PortraitFacing.facing(yaw: 1.4), .rightEdge)
        XCTAssertEqual(PortraitFacing.facing(yaw: 0.06), .camera)
        XCTAssertEqual(PortraitFacing.facing(yaw: -0.4), .camera)
        // Nothing that can be read as a picture has no face in it.
        XCTAssertEqual(PortraitFacing.of(Data("not a picture".utf8)), .noFace)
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
        XCTAssertEqual(error(400, "not json"), .refused(""))
    }

    func testAnAnswerWithoutAPictureIsUnreadable() {
        XCTAssertThrowsError(try OpenAIPortraitClient.picture(from: Data(#"{"data":[]}"#.utf8))) { error in
            XCTAssertEqual(error as? PortraitServiceError, .unreadable)
        }
        XCTAssertThrowsError(try OpenAIPortraitClient.picture(from: Data(#"{"data":[{"b64_json":"***"}]}"#.utf8))) { error in
            XCTAssertEqual(error as? PortraitServiceError, .unreadable)
        }
    }

    // MARK: - Builder

    func testTheModelIsBuiltFromTheFourPortraitsAndNotFromThePhotos() async throws {
        let scan = try store.save(try Self.shots())
        let portraits = FakePortraits()
        let service = FakeService([.success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(portraits.drawn.sorted { $0.number < $1.number }, [.front, .left, .right, .back])
        for view in ScanAngle.drawnViews {
            XCTAssertEqual(portraits.photoCounts[view], [view.references.count], "\(view)")
            XCTAssertEqual(try Data(contentsOf: store.portraitURL(view, for: scan)), FakePortraits.picture(of: view))
        }
        // The stand-in's left photo was taken facing the right edge, as a selfie camera
        // has it, so its picture is the model's right view.
        XCTAssertEqual(service.pictures, [[
            .front: FakePortraits.picture(of: .front),
            .right: FakePortraits.picture(of: .left),
            .left: FakePortraits.picture(of: .right),
            .back: FakePortraits.picture(of: .back),
        ]])
        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(builder.disclosure?.contains("five photos are sent to OpenAI"), true)
        XCTAssertEqual(builder.disclosure?.contains("Tripo"), true)
    }

    func testASideGoesByTheWayItsFaceLooksInThePicture() {
        let drawn: [ScanAngle: Data] = [
            .front: Data("front".utf8), .left: Data("left".utf8), .right: Data("right".utf8), .back: Data("back".utf8),
        ]
        func views(_ facings: [String: PictureFacing]) -> [ModelView: String] {
            HeadModelBuilder.views(from: drawn) { facings[String(decoding: $0, as: UTF8.self)] ?? .noFace }
                .mapValues { String(decoding: $0, as: UTF8.self) }
        }

        // Someone who turned the other way for each side photo.
        XCTAssertEqual(
            views(["left": .leftEdge, "right": .rightEdge]),
            [.front: "front", .left: "left", .right: "right", .back: "back"]
        )
        // A side that came out facing the camera, or with no face found, is left out.
        XCTAssertEqual(views(["left": .camera, "right": .leftEdge]), [.front: "front", .left: "right", .back: "back"])
        XCTAssertEqual(views(["right": .rightEdge]), [.front: "front", .right: "right", .back: "back"])
        // The same side twice counts once.
        XCTAssertEqual(views(["left": .rightEdge, "right": .rightEdge]), [.front: "front", .right: "left", .back: "back"])
        // A back with a face on it is no back.
        XCTAssertEqual(
            views(["left": .rightEdge, "right": .leftEdge, "back": .camera]),
            [.front: "front", .right: "left", .left: "right"]
        )
        // The front goes whatever is made of it.
        XCTAssertEqual(views(["front": .rightEdge])[.front], "front")
    }

    func testTryingAgainDoesNotHaveThePortraitsDrawnTwice() async throws {
        let scan = try store.save(try Self.shots())
        let portraits = FakePortraits()

        let refusing = HeadModelBuilder(service: FakeService([], startError: .busy), portraits: portraits, facing: FakePortraits.facing)
        await refusing.build(scan, in: store)?.value
        XCTAssertEqual(refusing.status(of: scan), .failed(try XCTUnwrap(ModelServiceError.busy.errorDescription)))

        let service = FakeService([.success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)
        await builder.build(scan, in: store)?.value

        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(portraits.drawn.count, 4, "The portraits that were already paid for must be reused.")
        XCTAssertEqual(service.pictures.first?.count, 4)
    }

    func testOnlyTheMissingPortraitsAreDrawn() async throws {
        let scan = try store.save(try Self.shots())
        // A scan whose front portrait was drawn by an earlier build.
        let kept = Data("the portrait from before".utf8)
        try kept.write(to: store.portraitURL(for: scan))
        let portraits = FakePortraits()
        let service = FakeService([.success(Self.done), .success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(Set(portraits.drawn), [.left, .right, .back])
        XCTAssertEqual(service.pictures.first?[.front], kept)
        XCTAssertEqual(service.pictures.first?.count, 4)
    }

    func testAScanThatHasItsModelIsNotBuiltASecondTime() async throws {
        let scan = try store.save(try Self.shots())
        let portraits = FakePortraits()
        let service = FakeService([.success(Self.done), .success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)
        await builder.build(scan, in: store)?.value
        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))

        // Every screen that shows the scan brings its model back; none of that, and no
        // later launch, starts another job or has another portrait drawn.
        builder.restore(scan, in: store)
        let relaunched = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)
        relaunched.restore(scan, in: store)
        await Task.yield()

        XCTAssertEqual(relaunched.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(service.pictures.count, 1)
        XCTAssertEqual(portraits.drawn.count, 4)
    }

    func testARefusedPortraitStartsNoModel() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: FakePortraits(error: .outOfCredit), facing: FakePortraits.facing)

        await builder.build(scan, in: store)?.value

        let message = try XCTUnwrap(PortraitServiceError.outOfCredit.errorDescription)
        XCTAssertEqual(builder.status(of: scan), .failed(message))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(state: .failed, failure: message))
        XCTAssertTrue(service.pictures.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.portraitURL(for: scan).path))
    }

    func testAViewTheServiceWillNotDrawIsDoneWithout() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.success(Self.done)])
        let portraits = FakePortraits(error: .refused("Not this one"), for: [.back])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(service.pictures.first.map { Set($0.keys) }, [.front, .left, .right])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.portraitURL(.back, for: scan).path))
    }

    func testTroubleWithOnePortraitStopsTheBuildAndKeepsTheOthers() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.success(Self.done)])
        // The front can't be done without, whatever the reason.
        let noFront = HeadModelBuilder(
            service: service,
            portraits: FakePortraits(error: .refused("Not this one"), for: [.front]),
            facing: FakePortraits.facing
        )
        await noFront.build(scan, in: store)?.value
        XCTAssertEqual(noFront.status(of: scan), .failed("Not this one"))
        XCTAssertTrue(service.pictures.isEmpty)
        // The three that were drawn are kept for the next try.
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.portraitURL(.left, for: scan).path))

        // A side that fails for a passing reason stops the build too, so it is tried again.
        let other = try store.save(try Self.shots())
        let busy = HeadModelBuilder(
            service: service,
            portraits: FakePortraits(error: .busy, for: [.right]),
            facing: FakePortraits.facing
        )
        await busy.build(other, in: store)?.value
        XCTAssertEqual(busy.status(of: other), .failed(try XCTUnwrap(PortraitServiceError.busy.errorDescription)))
        XCTAssertTrue(service.pictures.isEmpty)
    }

    func testWithNoModelServiceThePortraitOfTheFrontIsAllThatIsMade() async throws {
        let scan = try store.save(try Self.shots())
        let portraits = FakePortraits()
        let builder = HeadModelBuilder(service: nil, portraits: portraits, facing: FakePortraits.facing)

        XCTAssertFalse(builder.isAvailable)
        XCTAssertTrue(builder.tidiesPhotos)
        let task = try XCTUnwrap(builder.build(scan, in: store))
        XCTAssertEqual(builder.status(of: scan), .tidying)
        await task.value

        XCTAssertEqual(builder.status(of: scan), .none)
        XCTAssertNil(store.scan(scan.id)?.model)
        XCTAssertEqual(portraits.drawn, [.front])
        XCTAssertEqual(try Data(contentsOf: store.portraitURL(for: scan)), FakePortraits.picture(of: .front))
        XCTAssertNil(builder.ownModel)
        XCTAssertEqual(builder.disclosure?.contains("OpenAI"), true)
        XCTAssertEqual(builder.disclosure?.contains("Tripo"), false)

        // Asking for it again draws a new one.
        await builder.tidyAgain(scan, in: store)?.value
        XCTAssertEqual(portraits.drawn, [.front, .front])
    }

    func testABuildThatWasCutOffWhileTidyingCarriesOnAfterALaunch() async throws {
        let scan = try store.save(try Self.shots())
        // What the app leaves behind when it is closed before the portraits came back.
        try store.setModel(ScanModelRecord(state: .building), for: scan.id)
        let portraits = FakePortraits()
        let service = FakeService([.success(Self.done)])
        let builder = HeadModelBuilder(service: service, portraits: portraits, facing: FakePortraits.facing)

        builder.restore(scan, in: store)
        await builder.build(scan, in: store)?.value

        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(portraits.drawn.count, 4)
        XCTAssertEqual(service.pictures.count, 1)
    }

    func testTheViewsAndTheStepsOfABuildAreNoted() async throws {
        let scan = try store.save(try Self.shots())
        let builder = HeadModelBuilder(service: TwoStepService(), portraits: FakePortraits(), facing: FakePortraits.facing)

        await builder.build(scan, in: store)?.value

        let timing = try XCTUnwrap(builder.timings[scan.id])
        XCTAssertEqual(
            timing.split(separator: "·").map { $0.split(separator: " ").first.map(String.init) },
            ["Views", "Portrait", "Upload", "Model", "USDZ", "Download", "Total"]
        )
        XCTAssertTrue(timing.hasPrefix("Views front left back right · "))
        XCTAssertEqual(try String(contentsOf: store.timingURL(for: scan), encoding: .utf8), timing)

        // A build that only draws the portrait has one step to time.
        let other = try store.save(try Self.shots())
        let drawing = HeadModelBuilder(service: nil, portraits: FakePortraits())
        await drawing.build(other, in: store)?.value
        XCTAssertEqual(drawing.timings[other.id]?.hasPrefix("Portrait "), true)
    }

    func testAStandInModelIsNotTakenForThePersonsOwn() throws {
        let scan = try store.save(try Self.shots())
        try FakeService.model.write(to: store.modelURL(for: scan))
        try store.setModel(ScanModelRecord(jobID: "sample-1797850994.5", state: .ready), for: scan.id)

        let builder = HeadModelBuilder(service: nil, portraits: FakePortraits())
        builder.restore(scan, in: store)

        XCTAssertEqual(builder.status(of: scan), .none)
        XCTAssertNil(builder.ownModel)
    }

    func testWithoutAPictureServiceTheFrontPhotoGoesAsItIs() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.success(Self.done)])
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value

        XCTAssertFalse(builder.tidiesPhotos)
        XCTAssertEqual(service.pictures, [[.front: try Data(contentsOf: store.photoURL(.front, in: scan))]])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.portraitURL(for: scan).path))
        XCTAssertEqual(builder.disclosure, "The front photo is sent to Tripo to build your 3D model.")
        XCTAssertNil(HeadModelBuilder(service: nil).disclosure)
    }

    // MARK: - Stand-ins

    private nonisolated static var done: ModelJob {
        var job = ModelJob(id: "job", status: .succeeded, retryAfter: .zero)
        job.progress = 100
        job.modelURL = URL(string: "https://assets.example/model.usdz")
        return job
    }

    private static func shots() throws -> [ScanAngle: Shot] {
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = try XCTUnwrap(ShotProcessor.make(from: ScanSamples.jpeg(for: angle)))
        }
        return shots
    }

    private nonisolated static func answer(_ status: Int, _ body: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://api.openai.com")!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

/// A picture service that hands back a picture that says which view it is of, or refuses
/// some or all of the views.
nonisolated final class FakePortraits: PortraitService, @unchecked Sendable {
    static func picture(of view: ScanAngle) -> Data {
        Data("a portrait of the \(view.rawValue)".utf8)
    }

    /// Which way the head looks in each of the stand-in's pictures: the sides as a selfie
    /// camera has them, the left side facing the right edge of the picture.
    static let facing: HeadModelBuilder.Facing = { picture in
        switch picture {
        case FakePortraits.picture(of: .front): .camera
        case FakePortraits.picture(of: .left): .rightEdge
        case FakePortraits.picture(of: .right): .leftEdge
        default: .noFace
        }
    }

    private let lock = NSLock()
    private let error: PortraitServiceError?
    private let failing: Set<ScanAngle>
    private var asked: [ScanAngle] = []
    private var counts: [ScanAngle: [Int]] = [:]

    /// With an error and no views, every view fails with it.
    init(error: PortraitServiceError? = nil, for views: Set<ScanAngle> = Set(ScanAngle.allCases)) {
        self.error = error
        failing = views
    }

    /// The views that were asked for, in the order they were asked.
    var drawn: [ScanAngle] {
        lock.withLock { asked }
    }

    /// How many photos each request for a view was given.
    var photoCounts: [ScanAngle: [Int]] {
        lock.withLock { counts }
    }

    func portrait(of view: ScanAngle, from photos: [Data]) async throws -> Data {
        lock.withLock {
            asked.append(view)
            counts[view, default: []].append(photos.count)
        }
        if let error, failing.contains(view) { throw error }
        return Self.picture(of: view)
    }
}
