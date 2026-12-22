import Foundation

/// One job at a model service: a 3D model being built from a scan's photos.
nonisolated struct ModelJob: Equatable, Sendable {
    nonisolated enum Status: Equatable, Sendable {
        case waiting, running, succeeded, failed, canceled
    }

    /// The service's name for the job. A service may answer a check under a different name
    /// than it was asked about, when the job has moved on to a second step of its own:
    /// whoever follows the job carries on under the new name.
    var id: String
    var status: Status
    /// 0 to 100.
    var progress = 0
    /// Where the finished model can be fetched, as a USDZ file.
    var modelURL: URL?
    /// What the service said went wrong, when it failed.
    var failure: String?
    /// How long the service asks to be left alone before it is asked again.
    var retryAfter = Duration.seconds(5)
}

/// The sides a model service is shown a head from, in the order Tripo lists them. Left and
/// right go by the picture, the way Tripo's own examples have them: in the left view the
/// face points at the left edge of the picture, in the right view at the right edge.
nonisolated enum ModelView: String, CaseIterable, Sendable {
    case front, left, back, right
}

/// Something that turns pictures of a head into a 3D model.
nonisolated protocol HeadModelService: Sendable {
    /// Hands over the pictures, one a view, and starts a job. The front is always among
    /// them; the other views are there when there is a picture for them.
    func start(with pictures: [ModelView: Data]) async throws -> ModelJob
    /// How a job is doing.
    func job(_ id: String) async throws -> ModelJob
    /// Fetches a finished model and puts it at `destination`.
    func download(_ url: URL, to destination: URL) async throws
}

nonisolated enum ModelServiceError: LocalizedError, Equatable {
    /// The service didn't accept the API key.
    case keyRefused
    /// The account behind the key has no balance left to pay for a model.
    case outOfCredits
    /// Too many requests, or too many jobs at once.
    case busy
    /// The service turned the request or the pictures down, in its own words.
    case refused(String)
    /// The service couldn't be reached, or failed on its side.
    case unreachable
    /// The service answered with something this app can't read.
    case unreadable
    /// The job is still going after longer than a model should take.
    case tookTooLong

    var errorDescription: String? {
        switch self {
        case .keyRefused:
            "The 3D model service didn’t accept this app’s API key."
        case .outOfCredits:
            "The Tripo account behind this app has no balance left."
        case .busy:
            "The 3D model service is busy. Try again in a minute."
        case .refused(let reason):
            reason.isEmpty ? "The 3D model service turned these pictures down." : reason
        case .unreachable:
            "The 3D model service couldn’t be reached. Check your connection and try again."
        case .unreadable:
            "The 3D model service sent an answer Recrown couldn’t read."
        case .tookTooLong:
            "The 3D model is taking longer than usual. Try again to keep waiting."
        }
    }
}

/// Tripo's image to model, version 3 of its API. The pictures are uploaded, a textured
/// model is generated from them (from several views where there are several, otherwise
/// from the front alone), and that model is converted to USDZ, the one format the app can
/// show. Generation and conversion are two tasks at Tripo; `job(_:)` strings them
/// together, and names a job that has reached the conversion with `conversionPrefix`.
///
/// The key travels inside the app, where anyone with the app can read it and spend the
/// account's balance. That is acceptable for testing on your own phone and nowhere else, so
/// only debug builds use it: a release build sends the same requests to `ScanRelay`.
nonisolated struct TripoClient: HeadModelService {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// Marks the name of a job that is at its second step, the conversion to USDZ.
    static let conversionPrefix = "usdz:"
    /// How much of the progress the generation stands for; the conversion is the rest.
    static let generationShare = 90
    /// How long to leave a task alone between checks. Tripo suggests one to two seconds.
    static let pause = Duration.seconds(2)

    var apiKey: String
    /// The model Tripo's docs recommend for quality.
    var model = "v3.1-20260211"
    var baseURL = URL(string: "https://openapi.tripo3d.ai/v3")!
    var transport: Transport = { try await URLSession.shared.data(for: $0) }

    func start(with pictures: [ModelView: Data]) async throws -> ModelJob {
        guard pictures[.front] != nil else { throw ModelServiceError.refused("") }
        let views = ModelView.allCases.filter { pictures[$0] != nil }
        // The uploads go at the same time; the task waits for all of them.
        let tokens = try await withThrowingTaskGroup(of: (ModelView, String).self) { group in
            for view in views {
                guard let picture = pictures[view] else { continue }
                group.addTask {
                    (view, try await upload(picture, named: view.rawValue))
                }
            }
            var tokens: [ModelView: String] = [:]
            for try await (view, token) in group {
                tokens[view] = token
            }
            return tokens
        }

        let task: String
        if views.count == 1, let token = tokens[.front] {
            task = try await create("generation/image-to-model", GenerationBody(input: token, model: model))
        } else {
            // One object a view, each naming its picture. Tripo wants the front and at
            // least one other, and takes them in any order.
            let inputs = views.compactMap { view in tokens[view].map { [view.rawValue: $0] } }
            task = try await create("generation/multiview-to-model", MultiviewBody(inputs: inputs, model: model))
        }
        return ModelJob(id: task, status: .waiting, retryAfter: Self.pause)
    }

    func job(_ id: String) async throws -> ModelJob {
        if id.hasPrefix(Self.conversionPrefix) {
            let task = try await task(String(id.dropFirst(Self.conversionPrefix.count)))
            var job = Self.job(id, from: task)
            switch job.status {
            case .succeeded:
                guard let address = task.output?.modelUrl, let url = URL(string: address) else {
                    throw ModelServiceError.unreadable
                }
                job.modelURL = url
                job.progress = 100
            case .waiting, .running:
                job.status = .running
                job.progress = min(Self.generationShare + job.progress * (100 - Self.generationShare) / 100, 99)
            case .failed, .canceled:
                break
            }
            return job
        }

        let task = try await task(id)
        var job = Self.job(id, from: task)
        switch job.status {
        case .succeeded:
            // The model exists now, as GLB. The app shows USDZ, so it goes on to be converted.
            let conversion = try await create("models/convert", ConversionBody(input: id))
            return ModelJob(
                id: Self.conversionPrefix + conversion,
                status: .running,
                progress: Self.generationShare,
                retryAfter: Self.pause
            )
        case .waiting, .running:
            job.progress = job.progress * Self.generationShare / 100
        case .failed, .canceled:
            break
        }
        return job
    }

    func download(_ url: URL, to destination: URL) async throws {
        let fetched: URL
        do {
            let (file, response) = try await URLSession.shared.download(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ModelServiceError.unreachable }
            fetched = file
        } catch let error as ModelServiceError {
            throw error
        } catch {
            throw ModelServiceError.unreachable
        }
        let files = FileManager.default
        try? files.removeItem(at: destination)
        try files.moveItem(at: fetched, to: destination)
        // A model of someone's head is as personal as the photos it came from.
        try? files.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: destination.path)
    }

    // MARK: - Requests

    private func request(to path: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 60
        return request
    }

    /// Uploads a picture and gives back Tripo's token for it.
    private func upload(_ picture: Data, named name: String) async throws -> String {
        let boundary = "recrown-\(UUID().uuidString)"
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(name).jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(picture)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        var request = request(to: "files")
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        guard let token = try await send(request, as: Uploaded.self).fileToken, !token.isEmpty else {
            throw ModelServiceError.unreadable
        }
        return token
    }

    /// Starts a task and gives back its id.
    private func create(_ path: String, _ body: some Encodable) async throws -> String {
        var request = request(to: path)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(body)
        guard let id = try await send(request, as: TaskBody.self).taskId, !id.isEmpty else {
            throw ModelServiceError.unreadable
        }
        return id
    }

    private func task(_ id: String) async throws -> TaskBody {
        try await send(request(to: "tasks/\(id)"), as: TaskBody.self)
    }

    private func send<Body: Decodable>(_ request: URLRequest, as type: Body.Type) async throws -> Body {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw ModelServiceError.unreachable
        }
        guard let http = response as? HTTPURLResponse else { throw ModelServiceError.unreadable }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(for: http.statusCode, data)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let envelope = try? decoder.decode(Envelope<Body>.self, from: data) else {
            throw ModelServiceError.unreadable
        }
        // Tripo marks success with code 0, whatever the HTTP status says.
        guard envelope.code == 0 else { throw Self.error(for: http.statusCode, data) }
        guard let body = envelope.data else { throw ModelServiceError.unreadable }
        return body
    }

    // MARK: - Bodies and answers

    private struct GenerationBody: Encodable {
        /// The uploaded picture's token.
        var input: String
        var model: String
        var texture = true
        /// Off: the app shows the colour texture and has no use for the other maps.
        var pbr = false
        /// `fast` is quicker and loses texture detail, which a face can't spare.
        var textureQuality = "standard"
        /// Left alone, a mesh can run to over a million faces, far heavier than a phone
        /// needs; this many still holds a head.
        var faceLimit = 100_000
    }

    /// The same model from several views of the head.
    private struct MultiviewBody: Encodable {
        /// One object a view: the view's name and its uploaded picture's token.
        var inputs: [[String: String]]
        var model: String
        var texture = true
        var pbr = false
        var textureQuality = "standard"
        var faceLimit = 100_000
    }

    private struct ConversionBody: Encodable {
        /// The id of the generation task whose model is converted.
        var input: String
        var format = "USDZ"
    }

    private struct Envelope<Body: Decodable>: Decodable {
        var code: Int?
        var data: Body?
    }

    private struct Uploaded: Decodable {
        var fileToken: String?
    }

    private struct TaskBody: Decodable {
        var taskId: String?
        var status: String?
        var progress: Double?
        var output: Output?
        var errorMessage: String?

        struct Output: Decodable {
            var modelUrl: String?
        }
    }

    private struct ErrorBody: Decodable {
        var code: Int?
        var message: String?
    }

    /// A task's answer as a job, with the progress as Tripo gave it.
    private static func job(_ id: String, from task: TaskBody) -> ModelJob {
        let status: ModelJob.Status = switch task.status {
        case "success": .succeeded
        case "failed", "banned", "expired": .failed
        case "cancelled": .canceled
        case "queued": .waiting
        // Anything else, a status this app has not heard of included, is still on its way.
        default: .running
        }
        var job = ModelJob(id: id, status: status, retryAfter: pause)
        job.progress = min(max(Int((task.progress ?? 0).rounded()), 0), 100)
        if status == .failed {
            job.failure = task.errorMessage
        }
        return job
    }

    static func error(for statusCode: Int, _ data: Data) -> ModelServiceError {
        let body = try? JSONDecoder().decode(ErrorBody.self, from: data)
        switch (statusCode, body?.code) {
        case (401, _), (_, 2), (_, 1002):
            return .keyRefused
        case (_, 2010):
            return .outOfCredits
        case (429, _), (_, 1007), (_, 2000):
            return .busy
        case (500..., _):
            return .unreachable
        default:
            return .refused(body?.message ?? "")
        }
    }
}

/// Which model service this build of the app uses, if any.
nonisolated enum HeadModelConfiguration {
    /// The Info.plist entry the key is read from. It is filled in at build time from
    /// `TRIPO_API_KEY`, which `Config/Secrets.xcconfig` sets on the machine that builds.
    /// Empty in a release build.
    static let keyName = "TripoAPIKey"

    #if DEBUG
    /// The stand-in this launch runs with, if any: what `-mockModel` names. On the
    /// simulator it is `ready` unless the launch says `-mockModel real`. The simulator has
    /// no camera, so a scan there is made of sample photos; sending those to the picture
    /// and model services would be paid for and would show nobody's head.
    static var mockModel: String? {
        let asked = UserDefaults.standard.string(forKey: "mockModel")
        #if targetEnvironment(simulator)
        return asked == "real" ? nil : (asked ?? "ready")
        #else
        return asked
        #endif
    }
    #endif

    static func service() -> (any HeadModelService)? {
        #if DEBUG
        if let name = mockModel, let behavior = SampleModelService.Behavior(rawValue: name) {
            return SampleModelService(behavior: behavior)
        }
        #endif
        #if DEBUG
        let key = (Bundle.main.object(forInfoDictionaryKey: keyName) as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            return TripoClient(apiKey: key)
        }
        #endif
        return ScanRelay.baseURL.map { ScanRelay.modelService(at: $0) }
    }
}

#if DEBUG
/// A stand-in model service for development. It sends nothing anywhere, counts up for a few
/// seconds, and then hands back the head that ships with the app, never one built from
/// the photos.
nonisolated struct SampleModelService: HeadModelService {
    nonisolated enum Behavior: String, Sendable {
        case ready, fail
    }

    var behavior = Behavior.ready
    /// How long the pretend job takes.
    var duration = 8.0

    func start(with pictures: [ModelView: Data]) async throws -> ModelJob {
        ModelJob(id: "sample-\(Date.now.timeIntervalSince1970)", status: .waiting, retryAfter: .seconds(1))
    }

    func job(_ id: String) async throws -> ModelJob {
        let started = Double(id.dropFirst("sample-".count)) ?? 0
        let share = (Date.now.timeIntervalSince1970 - started) / duration
        var job = ModelJob(id: id, status: .running, retryAfter: .seconds(1))
        job.progress = Int(min(max(share, 0), 1) * 100)
        guard share >= 1 else { return job }
        switch behavior {
        case .ready:
            job.status = .succeeded
            job.modelURL = Bundle.main.url(forResource: "Head", withExtension: "usdz")
        case .fail:
            job.status = .failed
            job.failure = "This is the sample service pretending to fail."
        }
        return job
    }

    func download(_ url: URL, to destination: URL) async throws {
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.copyItem(at: url, to: destination)
    }
}
#endif
