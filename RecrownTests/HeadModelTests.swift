import XCTest
@testable import Recrown

/// The Tripo client against canned answers, and the model builder against a stand-in
/// service. Nothing here reaches the network.
@MainActor
final class HeadModelTests: XCTestCase {
    private var store: ScanStore!

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "HeadModelTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws {
        store.clear()
        store = nil
    }

    // MARK: - Tripo client

    func testStartUploadsOnePictureAndAsksForATexturedModel() async throws {
        let sent = Sent()
        let client = TripoClient(apiKey: "test-key") { request in
            sent.add(request)
            return request.url?.lastPathComponent == "files"
                ? Self.answer(200, #"{"code":0,"data":{"file_token":"file_abc"}}"#)
                : Self.answer(200, #"{"code":0,"data":{"task_id":"task-1"}}"#)
        }

        let job = try await client.start(with: [.front: Data("the picture".utf8)])

        XCTAssertEqual(job.id, "task-1")
        XCTAssertEqual(job.status, .waiting)
        XCTAssertEqual(sent.requests.count, 2)

        let upload = sent.requests[0]
        XCTAssertEqual(upload.url?.absoluteString, "https://openapi.tripo3d.ai/v3/files")
        XCTAssertEqual(upload.httpMethod, "POST")
        XCTAssertEqual(upload.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        XCTAssertEqual(upload.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary="), true)
        let form = String(decoding: try XCTUnwrap(upload.httpBody), as: UTF8.self)
        XCTAssertTrue(form.contains(#"name="file"; filename="front.jpg""#))
        XCTAssertTrue(form.contains("Content-Type: image/jpeg"))
        XCTAssertTrue(form.contains("the picture"))

        let create = sent.requests[1]
        XCTAssertEqual(create.url?.absoluteString, "https://openapi.tripo3d.ai/v3/generation/image-to-model")
        XCTAssertEqual(create.httpMethod, "POST")
        XCTAssertEqual(create.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(create.httpBody)) as? [String: Any])
        XCTAssertEqual(body["input"] as? String, "file_abc")
        XCTAssertEqual(body["model"] as? String, "v3.1-20260211")
        XCTAssertEqual(body["texture"] as? Bool, true)
        XCTAssertEqual(body["pbr"] as? Bool, false)
        XCTAssertEqual(body["texture_quality"] as? String, "standard")
        XCTAssertEqual(body["face_limit"] as? Int, 100_000)
    }

    func testSeveralViewsAreUploadedAndGoToTheMultiViewModel() async throws {
        let sent = Sent()
        let client = TripoClient(apiKey: "test-key") { request in
            sent.add(request)
            guard request.url?.lastPathComponent == "files" else {
                return Self.answer(200, #"{"code":0,"data":{"task_id":"task-9"}}"#)
            }
            // The token says which file it is for.
            let form = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            let name = form.components(separatedBy: #"filename=""#).dropFirst().first?
                .components(separatedBy: ".jpg").first ?? "none"
            return Self.answer(200, #"{"code":0,"data":{"file_token":"file_\#(name)"}}"#)
        }

        let job = try await client.start(with: [
            .right: Data("r".utf8), .front: Data("f".utf8), .back: Data("b".utf8), .left: Data("l".utf8),
        ])

        XCTAssertEqual(job.id, "task-9")
        XCTAssertEqual(sent.requests.count, 5)
        XCTAssertEqual(sent.requests.prefix(4).map { $0.url?.lastPathComponent }, ["files", "files", "files", "files"])
        let create = try XCTUnwrap(sent.requests.last)
        XCTAssertEqual(create.url?.absoluteString, "https://openapi.tripo3d.ai/v3/generation/multiview-to-model")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(create.httpBody)) as? [String: Any])
        XCTAssertEqual(body["inputs"] as? [[String: String]], [
            ["front": "file_front"], ["left": "file_left"], ["back": "file_back"], ["right": "file_right"],
        ])
        XCTAssertNil(body["input"])
        XCTAssertEqual(body["model"] as? String, "v3.1-20260211")
        XCTAssertEqual(body["texture"] as? Bool, true)
        XCTAssertEqual(body["pbr"] as? Bool, false)
        XCTAssertEqual(body["texture_quality"] as? String, "standard")
        XCTAssertEqual(body["face_limit"] as? Int, 100_000)

        // Two views are enough for it; the ones there is no picture for are left out.
        let two = Sent()
        let other = TripoClient(apiKey: "test-key") { request in
            two.add(request)
            return request.url?.lastPathComponent == "files"
                ? Self.answer(200, #"{"code":0,"data":{"file_token":"file_x"}}"#)
                : Self.answer(200, #"{"code":0,"data":{"task_id":"task-2"}}"#)
        }
        _ = try await other.start(with: [.front: Data("f".utf8), .back: Data("b".utf8)])
        let inputs = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(two.requests.last?.httpBody)) as? [String: Any])["inputs"]
        XCTAssertEqual(inputs as? [[String: String]], [["front": "file_x"], ["back": "file_x"]])

        // Without the front there is nothing to start from.
        do {
            _ = try await other.start(with: [.left: Data("l".utf8)])
            XCTFail("A job with no front view was expected to be turned away.")
        } catch {
            XCTAssertEqual(error as? ModelServiceError, .refused(""))
        }
    }

    func testAGeneratedModelGoesOnToBeConvertedToUSDZ() async throws {
        let sent = Sent()
        let client = TripoClient(apiKey: "test-key") { request in
            sent.add(request)
            return request.httpMethod == "POST"
                ? Self.answer(200, #"{"code":0,"data":{"task_id":"task-2"}}"#)
                : Self.answer(200, """
                {"code":0,"data":{"task_id":"task-1","type":"image_to_model","status":"success","progress":100,
                 "output":{"model_url":"https://cdn.example/model.glb","rendered_image_url":"https://cdn.example/r.webp"}}}
                """)
        }

        let job = try await client.job("task-1")

        XCTAssertEqual(job.id, "usdz:task-2")
        XCTAssertEqual(job.status, .running)
        XCTAssertEqual(job.progress, 90)
        XCTAssertNil(job.modelURL, "The GLB is not what the app shows.")
        XCTAssertEqual(sent.requests.map { $0.url?.absoluteString }, [
            "https://openapi.tripo3d.ai/v3/tasks/task-1",
            "https://openapi.tripo3d.ai/v3/models/convert",
        ])
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(sent.requests[1].httpBody)) as? [String: String])
        XCTAssertEqual(body, ["input": "task-1", "format": "USDZ"])
    }

    func testAConvertedModelIsReadyAtItsAddress() async throws {
        let sent = Sent()
        let client = TripoClient(apiKey: "test-key") { request in
            sent.add(request)
            return Self.answer(200, """
            {"code":0,"data":{"task_id":"task-2","type":"convert_model","status":"success","progress":100,
             "output":{"model_url":"https://cdn.example/converted-model"}}}
            """)
        }

        let job = try await client.job("usdz:task-2")

        XCTAssertEqual(sent.requests.map { $0.url?.absoluteString }, ["https://openapi.tripo3d.ai/v3/tasks/task-2"])
        XCTAssertEqual(job.id, "usdz:task-2")
        XCTAssertEqual(job.status, .succeeded)
        XCTAssertEqual(job.progress, 100)
        XCTAssertEqual(job.modelURL?.absoluteString, "https://cdn.example/converted-model")
    }

    func testTasksOnTheirWayAndFailedTasksAreRead() async throws {
        func job(_ id: String, _ data: String) async throws -> ModelJob {
            try await TripoClient(apiKey: "test-key") { _ in Self.answer(200, #"{"code":0,"data":\#(data)}"#) }.job(id)
        }

        let queued = try await job("task-1", #"{"status":"queued","progress":0}"#)
        XCTAssertEqual(queued.status, .waiting)
        XCTAssertEqual(queued.retryAfter, .seconds(2))

        let running = try await job("task-1", #"{"status":"running","progress":50}"#)
        XCTAssertEqual(running.status, .running)
        XCTAssertEqual(running.progress, 45, "Generation is nine tenths of the way.")

        let converting = try await job("usdz:task-2", #"{"status":"running","progress":50}"#)
        XCTAssertEqual(converting.status, .running)
        XCTAssertEqual(converting.progress, 95)

        let unheardOf = try await job("task-1", #"{"status":"unknown","progress":10.0}"#)
        XCTAssertEqual(unheardOf.status, .running)

        let failed = try await job("task-1", #"{"status":"failed","progress":30,"error_code":2018,"error_message":"Task processing timeout"}"#)
        XCTAssertEqual(failed.status, .failed)
        XCTAssertEqual(failed.failure, "Task processing timeout")

        let canceled = try await job("usdz:task-2", #"{"status":"cancelled","progress":0}"#)
        XCTAssertEqual(canceled.status, .canceled)
    }

    func testAnEmptyBalanceIsReportedAsOutOfCredits() async {
        let client = TripoClient(apiKey: "test-key") { _ in
            Self.answer(403, #"{"code":2010,"status":"error","message":"Insufficient balance","suggestion":"Please top up your balance"}"#)
        }
        do {
            _ = try await client.start(with: [.front: Data([1])])
            XCTFail("An empty balance was expected to be turned away.")
        } catch {
            XCTAssertEqual(error as? ModelServiceError, .outOfCredits)
        }
    }

    func testAnswersTheAppCannotReadAreSaidToBeUnreadable() async {
        for body in ["<html>", #"{"code":0}"#, #"{"code":0,"data":{}}"#] {
            let client = TripoClient(apiKey: "test-key") { _ in Self.answer(200, body) }
            do {
                _ = try await client.start(with: [.front: Data([1])])
                XCTFail("\(body) was expected to be unreadable.")
            } catch {
                XCTAssertEqual(error as? ModelServiceError, .unreadable, body)
            }
        }
    }

    func testErrorsAreToldApart() {
        func error(_ status: Int, _ body: String = "") -> ModelServiceError {
            TripoClient.error(for: status, Data(body.utf8))
        }
        XCTAssertEqual(error(401, #"{"code":1002,"message":"Authentication failed"}"#), .keyRefused)
        XCTAssertEqual(error(401), .keyRefused)
        XCTAssertEqual(error(403, #"{"code":2010,"message":"Insufficient balance"}"#), .outOfCredits)
        XCTAssertEqual(error(429, #"{"code":2000,"message":"You have exceeded the limit of generation"}"#), .busy)
        XCTAssertEqual(error(429), .busy)
        XCTAssertEqual(error(503, #"{"code":1008,"message":"Unavailable"}"#), .unreachable)
        XCTAssertEqual(
            error(400, #"{"code":2008,"message":"The input is rejected due to violation of content policy"}"#),
            .refused("The input is rejected due to violation of content policy")
        )
        // A success status with an error code inside is still an error.
        XCTAssertEqual(error(200, #"{"code":1004,"message":"Invalid parameter"}"#), .refused("Invalid parameter"))
    }

    // MARK: - Builder

    func testBuilderRunsAJobToAReadyModel() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.success(Self.job(.running, progress: 40)), .success(Self.job(.succeeded))])
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(jobID: "job-1", state: .ready))
        XCTAssertEqual(service.photoCounts, [1])
        XCTAssertEqual(try Data(contentsOf: store.modelURL(for: scan)), FakeService.model)

        // A later launch finds the model without asking the service for anything.
        let relaunched = HeadModelBuilder(service: FakeService([]))
        relaunched.restore(scan, in: store)
        XCTAssertEqual(relaunched.status(of: scan), .ready(store.modelURL(for: scan)))
    }

    func testTryingAgainAfterATroubledCheckKeepsTheSameJob() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([.failure(.busy), .success(Self.job(.succeeded))])
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value
        XCTAssertEqual(builder.status(of: scan), .failed(try XCTUnwrap(ModelServiceError.busy.errorDescription)))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(jobID: "job-1", state: .building))

        await builder.build(scan, in: store)?.value
        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(service.photoCounts.count, 1, "The job that was already paid for must be reused, not started again.")
    }

    func testAFailedJobIsRecordedAndTheNextTryStartsAfresh() async throws {
        let scan = try store.save(try Self.shots())
        var failed = Self.job(.failed)
        failed.failure = "Too blurry"
        let service = FakeService([.success(failed), .success(Self.job(.succeeded))])
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value
        XCTAssertEqual(builder.status(of: scan), .failed("Too blurry"))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(jobID: "job-1", state: .failed, failure: "Too blurry"))

        await builder.build(scan, in: store)?.value
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(jobID: "job-2", state: .ready))
    }

    func testARefusedStartLeavesNoJobBehind() async throws {
        let scan = try store.save(try Self.shots())
        let service = FakeService([], startError: .outOfCredits)
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value

        let message = try XCTUnwrap(ModelServiceError.outOfCredits.errorDescription)
        XCTAssertEqual(builder.status(of: scan), .failed(message))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(state: .failed, failure: message))
    }

    func testAJobThatMovesOnIsFollowedUnderItsNewName() async throws {
        let scan = try store.save(try Self.shots())
        let service = TwoStepService()
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(service.asked, ["step-1", "step-2"])
        XCTAssertEqual(builder.status(of: scan), .ready(store.modelURL(for: scan)))
        XCTAssertEqual(store.scan(scan.id)?.model, ScanModelRecord(jobID: "step-2", state: .ready))
    }

    func testWithNoPictureServiceOnlyTheFrontPhotoIsHandedOver() async throws {
        let scan = try store.save(try Self.shots())
        let service = TwoStepService()
        let builder = HeadModelBuilder(service: service)

        await builder.build(scan, in: store)?.value

        XCTAssertEqual(service.given, [.front: try Data(contentsOf: store.photoURL(.front, in: scan))])
        XCTAssertEqual(builder.disclosure, "The front photo is sent to Tripo to build your 3D model.")
    }

    func testNothingIsBuiltWithoutAService() throws {
        let scan = try store.save(try Self.shots())
        let builder = HeadModelBuilder(service: nil)

        XCTAssertFalse(builder.isAvailable)
        XCTAssertNil(builder.build(scan, in: store))
        XCTAssertEqual(builder.status(of: scan), .none)
        XCTAssertNil(store.scan(scan.id)?.model)
    }

    // MARK: - Stand-ins

    private static func shots() throws -> [ScanAngle: Shot] {
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = try XCTUnwrap(ShotProcessor.make(from: ScanSamples.jpeg(for: angle)))
        }
        return shots
    }

    private nonisolated static func job(_ status: ModelJob.Status, progress: Int = 0) -> ModelJob {
        var job = ModelJob(id: "job", status: status, retryAfter: .zero)
        job.progress = status == .succeeded ? 100 : progress
        if status == .succeeded {
            job.modelURL = URL(string: "https://assets.example/model.usdz")
        }
        return job
    }

    private nonisolated static func answer(_ status: Int, _ body: String, headers: [String: String] = [:]) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://openapi.tripo3d.ai")!, statusCode: status, httpVersion: nil, headerFields: headers)!
        return (Data(body.utf8), response)
    }
}

/// The requests a client made, collected from wherever it made them.
nonisolated final class Sent: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [URLRequest] = []

    var requests: [URLRequest] {
        lock.withLock { kept }
    }

    func add(_ request: URLRequest) {
        lock.withLock { kept.append(request) }
    }
}

/// A model service that answers from a script: each check of a job takes the next answer.
nonisolated final class FakeService: HeadModelService, @unchecked Sendable {
    static let model = Data("a model".utf8)

    private let lock = NSLock()
    private var answers: [Result<ModelJob, ModelServiceError>]
    private let startError: ModelServiceError?
    private var counts: [Int] = []
    private var given: [[ModelView: Data]] = []

    init(_ answers: [Result<ModelJob, ModelServiceError>], startError: ModelServiceError? = nil) {
        self.answers = answers
        self.startError = startError
    }

    /// How many pictures each started job was given.
    var photoCounts: [Int] {
        lock.withLock { counts }
    }

    /// The pictures each started job was given, by view.
    var pictures: [[ModelView: Data]] {
        lock.withLock { given }
    }

    func start(with pictures: [ModelView: Data]) async throws -> ModelJob {
        if let startError { throw startError }
        let number = lock.withLock {
            counts.append(pictures.count)
            given.append(pictures)
            return counts.count
        }
        return ModelJob(id: "job-\(number)", status: .waiting, retryAfter: .zero)
    }

    func job(_ id: String) async throws -> ModelJob {
        let next = lock.withLock { answers.isEmpty ? nil : answers.removeFirst() }
        guard let next else { throw ModelServiceError.unreadable }
        var job = try next.get()
        job.id = id
        return job
    }

    func download(_ url: URL, to destination: URL) async throws {
        try Self.model.write(to: destination)
    }
}

/// A model service whose job changes its name halfway, the way Tripo's does when the
/// generated model goes on to be converted.
nonisolated final class TwoStepService: HeadModelService, @unchecked Sendable {
    private let lock = NSLock()
    private var names: [String] = []
    private var pictures: [ModelView: Data] = [:]

    /// The names the job was asked about, in order.
    var asked: [String] {
        lock.withLock { names }
    }

    /// The pictures the job was started with.
    var given: [ModelView: Data] {
        lock.withLock { pictures }
    }

    func start(with photos: [ModelView: Data]) async throws -> ModelJob {
        lock.withLock { pictures = photos }
        return ModelJob(id: "step-1", status: .waiting, retryAfter: .zero)
    }

    func job(_ id: String) async throws -> ModelJob {
        lock.withLock { names.append(id) }
        if id == "step-1" {
            return ModelJob(id: "step-2", status: .running, progress: 90, retryAfter: .zero)
        }
        var job = ModelJob(id: id, status: .succeeded, progress: 100, retryAfter: .zero)
        job.modelURL = URL(string: "https://assets.example/model.usdz")
        return job
    }

    func download(_ url: URL, to destination: URL) async throws {
        try FakeService.model.write(to: destination)
    }
}
