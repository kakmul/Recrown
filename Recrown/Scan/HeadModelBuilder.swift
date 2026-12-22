import Foundation
import Observation

/// Has the 3D model of a scan built and keeps track of how far along each one is.
///
/// Where there is a picture service the scan's photos go to it first, to be tidied into
/// four pictures of the head (front, both sides and back), and the model service gets
/// those; otherwise it gets the front photo as it was taken. A build with a picture
/// service and no model service stops at the portrait of the front. With neither, nothing
/// is built and nothing leaves the phone.
@Observable
final class HeadModelBuilder {
    enum Status: Equatable {
        /// No model, and none on the way.
        case none
        /// The photos are with the picture service, being tidied into pictures of the head.
        case tidying
        case building(progress: Int)
        /// The model's file on this phone.
        case ready(URL)
        /// What went wrong, worded for the person.
        case failed(String)
    }

    static let shared = HeadModelBuilder(
        service: HeadModelConfiguration.service(),
        portraits: HeadModelConfiguration.portraitService()
    )

    /// How long a job may run before the app stops waiting for it.
    static let patience = Duration.seconds(40 * 60)

    private(set) var statuses: [UUID: Status] = [:]
    /// The newest finished model of the person's own head: its file on this phone. The 3D
    /// heads around the app show it in place of the sample head once it exists.
    private(set) var ownModel: URL? = HeadModelBuilder.debugModel

    /// Which views each scan's newest model was built from and how long the steps took, in
    /// words: "Views front left back right · Portrait 48 s · Model 40 s · Total 97 s". It
    /// is there for looking at a build while testing: debug builds show it under the model
    /// and write it next to the scan.
    private(set) var timings: [UUID: String] = [:]

    /// Tells which way the head in a drawn picture looks.
    typealias Facing = @Sendable (Data) -> PictureFacing

    @ObservationIgnored private let service: (any HeadModelService)?
    @ObservationIgnored private let portraits: (any PortraitService)?
    @ObservationIgnored private let facing: Facing
    @ObservationIgnored private var jobs: [UUID: Task<Void, Never>] = [:]
    /// The views each scan's newest job was started with, for the note of its times.
    @ObservationIgnored private var sent: [UUID: String] = [:]
    /// The moments the steps of a build ended, the first being when it began. Missing
    /// for a build that was picked up halfway, whose times would say nothing.
    @ObservationIgnored private var laps: [UUID: [(step: String, end: ContinuousClock.Instant)]] = [:]

    init(
        service: (any HeadModelService)?,
        portraits: (any PortraitService)? = nil,
        facing: @escaping Facing = PortraitFacing.of
    ) {
        self.service = service
        self.portraits = portraits
        self.facing = facing
    }

    /// False when this build has no model service, so no 3D models are built.
    var isAvailable: Bool {
        service != nil
    }

    /// True when the photos are tidied into pictures of the head by the picture service.
    var tidiesPhotos: Bool {
        portraits != nil
    }

    /// True when the models come from the stand-in service and are not of the person.
    var isSample: Bool {
        #if DEBUG
        service is SampleModelService
        #else
        false
        #endif
    }

    /// Where a scan's photos go when it is built, said in full for the person. Missing
    /// when nothing leaves the phone.
    var disclosure: String? {
        if isSample { return nil }
        switch (portraits != nil, service) {
        case (true, .some):
            let route = "Your five photos are sent to OpenAI, which draws four portraits of your head from them: front, both sides and back. Those portraits are sent to Tripo to build your 3D model."
            return portraits is RelayPortraitClient
                ? route + " Both go through Recrown’s server, which keeps no copy."
                : route
        case (true, .none):
            return "Four of the photos are sent to OpenAI, which draws one portrait of your head from them."
        case (false, .some):
            return "The front photo is sent to Tripo to build your 3D model."
        case (false, .none):
            return nil
        }
    }

    func status(of scan: Scan) -> Status {
        statuses[scan.id] ?? .none
    }

    /// Brings a scan's status back after a launch, and picks its job up again if it was
    /// still being built when the app was closed.
    func restore(_ scan: Scan, in store: ScanStore = .shared) {
        guard statuses[scan.id] == nil else { return }
        guard let record = store.scan(scan.id)?.model else { return }
        switch record.state {
        case .ready:
            let file = store.modelURL(for: scan)
            // A model the stand-in service handed out is not of the person. A build that
            // doesn't use the stand-in must not show it as theirs.
            let isStandIn = record.jobID?.hasPrefix("sample-") == true
            if FileManager.default.fileExists(atPath: file.path), isSample || !isStandIn {
                statuses[scan.id] = .ready(file)
                ownModel = file
            }
        case .building:
            build(scan, in: store)
        case .failed:
            statuses[scan.id] = .failed(record.failure ?? "Your 3D model couldn’t be built.")
        }
    }

    /// Builds the model, or carries on with a job that was already started: asking twice
    /// never starts, or pays for, a second job while the first is unfinished. A scan gets
    /// one model: once it is ready nothing in the app has it built again, since each one
    /// is paid for. Only a build that failed can be tried again.
    @discardableResult
    func build(_ scan: Scan, in store: ScanStore = .shared) -> Task<Void, Never>? {
        guard service != nil || portraits != nil else { return nil }
        if let running = jobs[scan.id] { return running }
        statuses[scan.id] = portraits == nil ? .building(progress: 0) : .tidying
        let task = Task {
            await run(scan, in: store)
            jobs[scan.id] = nil
        }
        jobs[scan.id] = task
        return task
    }

    /// Has the portraits drawn afresh, and whatever is built from them built again. The
    /// picture service is paid for the new drawings.
    @discardableResult
    func tidyAgain(_ scan: Scan, in store: ScanStore = .shared) -> Task<Void, Never>? {
        if let running = jobs[scan.id] { return running }
        for view in ScanAngle.drawnViews {
            try? FileManager.default.removeItem(at: store.portraitURL(view, for: scan))
        }
        try? store.setModel(nil, for: scan.id)
        return build(scan, in: store)
    }

    /// Forgets everything, for when the scans themselves are cleared.
    func reset() {
        for job in jobs.values {
            job.cancel()
        }
        jobs = [:]
        statuses = [:]
        timings = [:]
        laps = [:]
        sent = [:]
        ownModel = nil
    }

    /// `-debugModel /path/to/model.usdz` shows that file as the person's own model, for
    /// looking at how a model fits the stage without building one.
    private static var debugModel: URL? {
        #if DEBUG
        if let path = UserDefaults.standard.string(forKey: "debugModel"),
           FileManager.default.fileExists(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        #endif
        return nil
    }

    // MARK: - One job

    private func run(_ scan: Scan, in store: ScanStore) async {
        let record = store.scan(scan.id)?.model
        let jobID: String
        if service != nil, let record, record.state == .building, let known = record.jobID {
            jobID = known
            statuses[scan.id] = .building(progress: 0)
            laps[scan.id] = nil
        } else {
            laps[scan.id] = [(step: "", end: .now)]
            timings[scan.id] = nil
            sent[scan.id] = nil
            do {
                // Noted before anything is sent, so a launch that finds the note carries on
                // from here instead of leaving the scan without its model.
                try? store.setModel(ScanModelRecord(state: .building), for: scan.id)
                let pictures = try await pictures(for: scan, in: store)
                if portraits != nil {
                    lap("Portrait", of: scan)
                }
                guard let service else {
                    // Only the portrait was asked for, and it is there now.
                    try? store.setModel(nil, for: scan.id)
                    statuses[scan.id] = nil
                    noteTimes(of: scan, in: store)
                    return
                }
                statuses[scan.id] = .building(progress: 0)
                sent[scan.id] = ModelView.allCases.filter { pictures[$0] != nil }.map(\.rawValue).joined(separator: " ")
                let job = try await Task.detached(priority: .userInitiated) {
                    try await service.start(with: pictures)
                }.value
                lap("Upload", of: scan)
                jobID = job.id
                try? store.setModel(ScanModelRecord(jobID: jobID, state: .building), for: scan.id)
            } catch is CancellationError {
                statuses[scan.id] = nil
                return
            } catch {
                // No job exists, so there is nothing to pick up later.
                let message = Self.describe(error)
                try? store.setModel(ScanModelRecord(state: .failed, failure: message), for: scan.id)
                statuses[scan.id] = .failed(message)
                return
            }
        }
        guard let service else { return }

        do {
            try await follow(jobID, of: scan, in: store, with: service)
        } catch is CancellationError {
            statuses[scan.id] = nil
        } catch {
            // The job may still be running at the service. Its record stays as it is, so
            // trying again goes back to the same job.
            statuses[scan.id] = .failed(Self.describe(error))
        }
    }

    /// What a scan's model is built from: where there is a picture service, the tidied
    /// pictures of the head, each in the view it shows; otherwise the front photo itself.
    private func pictures(for scan: Scan, in store: ScanStore) async throws -> [ModelView: Data] {
        let portraits = portraits
        let facing = facing
        let buildsModel = service != nil
        return try await Task.detached(priority: .userInitiated) {
            guard let portraits else {
                // Photos as they were taken don't line up as views of one head, so only
                // the front one goes.
                return [.front: try Data(contentsOf: store.photoURL(.front, in: scan))]
            }

            // A picture that was drawn before is kept with the scan, so trying again
            // after trouble doesn't have it drawn, and paid for, a second time.
            let views = buildsModel ? ScanAngle.drawnViews : [.front]
            var drawn: [ScanAngle: Data] = [:]
            var missing: [ScanAngle] = []
            for view in views {
                if let kept = try? Data(contentsOf: store.portraitURL(view, for: scan)), !kept.isEmpty {
                    drawn[view] = kept
                } else {
                    missing.append(view)
                }
            }
            // Only the photos a missing picture is drawn from are read, and so sent.
            var photos: [ScanAngle: Data] = [:]
            for angle in Set(missing.flatMap(\.references)) {
                photos[angle] = try Data(contentsOf: store.photoURL(angle, in: scan))
            }

            // The pictures are drawn at the same time. One that fails doesn't cut the
            // others short: a drawing that is under way is paid for either way.
            let results = await withTaskGroup(of: (ScanAngle, Result<Data, any Error>).self) { group in
                for view in missing {
                    let references = view.references.compactMap { photos[$0] }
                    group.addTask {
                        do {
                            return (view, .success(try await portraits.portrait(of: view, from: references)))
                        } catch {
                            return (view, .failure(error))
                        }
                    }
                }
                var results: [ScanAngle: Result<Data, any Error>] = [:]
                for await (view, result) in group {
                    results[view] = result
                }
                return results
            }

            var trouble: (any Error)?
            for view in missing {
                guard let result = results[view] else { continue }
                switch result {
                case .success(let picture):
                    try picture.write(to: store.portraitURL(view, for: scan), options: [.atomic, .completeFileProtection])
                    drawn[view] = picture
                case .failure(let error):
                    // A side or the back that the service won't draw is done without.
                    // Anything else, and any trouble with the front, stops the build.
                    if view != .front, let known = error as? PortraitServiceError, case .refused = known {
                        continue
                    }
                    trouble = trouble ?? error
                }
            }
            if let trouble { throw trouble }
            return Self.views(from: drawn, facing: facing)
        }.value
    }

    /// Which view of the head each drawn picture is to the model service. A side goes by
    /// the way its face points in the picture, not by the photo it was drawn from: people
    /// turn either way for a side photo, and a picture can come out mirrored. A side whose
    /// face isn't found in profile, a second picture of the same side and a back with a
    /// face on it are left out: a picture in the wrong place spoils a model more than a
    /// missing one.
    nonisolated static func views(from drawn: [ScanAngle: Data], facing: Facing) -> [ModelView: Data] {
        var views: [ModelView: Data] = [:]
        views[.front] = drawn[.front]
        for side in [ScanAngle.left, .right] {
            guard let picture = drawn[side] else { continue }
            let view: ModelView
            switch facing(picture) {
            case .leftEdge: view = .left
            case .rightEdge: view = .right
            case .camera, .noFace: continue
            }
            if views[view] == nil {
                views[view] = picture
            }
        }
        if let back = drawn[.back], facing(back) == .noFace {
            views[.back] = back
        }
        return views
    }

    private func follow(_ started: String, of scan: Scan, in store: ScanStore, with service: any HeadModelService) async throws {
        let deadline = ContinuousClock.now + Self.patience
        var jobID = started
        var misses = 0
        while true {
            try Task.checkCancellation()
            let job: ModelJob
            do {
                job = try await service.job(jobID)
                misses = 0
                if job.id != jobID {
                    // The job has moved on to a step with a name of its own. The new name
                    // is noted at once, so a later launch carries on from that step.
                    jobID = job.id
                    try? store.setModel(ScanModelRecord(jobID: jobID, state: .building), for: scan.id)
                    lap("Model", of: scan)
                }
            } catch ModelServiceError.unreachable where misses < 4 {
                // A dropped connection is worth a few more tries before giving up.
                misses += 1
                try await Task.sleep(for: .seconds(3))
                continue
            }

            switch job.status {
            case .succeeded:
                guard let remote = job.modelURL else { throw ModelServiceError.unreadable }
                // A job that moved on has had its model timed already: this is the second step.
                lap(jobID == started ? "Model" : "USDZ", of: scan)
                let destination = store.modelURL(for: scan)
                try await Task.detached(priority: .userInitiated) {
                    try await service.download(remote, to: destination)
                }.value
                lap("Download", of: scan)
                noteTimes(of: scan, in: store)
                try? store.setModel(ScanModelRecord(jobID: jobID, state: .ready), for: scan.id)
                statuses[scan.id] = .ready(destination)
                ownModel = destination
                return
            case .failed, .canceled:
                let message = job.failure ?? "The 3D model service couldn’t build a model from these photos."
                try? store.setModel(ScanModelRecord(jobID: jobID, state: .failed, failure: message), for: scan.id)
                statuses[scan.id] = .failed(message)
                return
            case .waiting, .running:
                statuses[scan.id] = .building(progress: job.progress)
                guard ContinuousClock.now < deadline else { throw ModelServiceError.tookTooLong }
                try await Task.sleep(for: job.retryAfter)
            }
        }
    }

    // MARK: - Times

    /// Notes that a step of a scan's build has just ended.
    private func lap(_ step: String, of scan: Scan) {
        laps[scan.id]?.append((step: step, end: .now))
    }

    /// Puts a finished build's times into words, where the card can show them.
    private func noteTimes(of scan: Scan, in store: ScanStore) {
        guard let all = laps[scan.id], let began = all.first?.end, let ended = all.last?.end, all.count > 1 else { return }
        func seconds(_ time: Duration) -> Int {
            Int((Double(time.components.seconds) + Double(time.components.attoseconds) / 1e18).rounded())
        }
        var parts: [String] = []
        if let views = sent[scan.id] {
            parts.append("Views \(views)")
        }
        for (before, lap) in zip(all, all.dropFirst()) {
            parts.append("\(lap.step) \(seconds(lap.end - before.end)) s")
        }
        parts.append("Total \(seconds(ended - began)) s")
        let summary = parts.joined(separator: " · ")
        timings[scan.id] = summary
        laps[scan.id] = nil
        #if DEBUG
        print("[Recrown] build times:", summary)
        try? Data(summary.utf8).write(to: store.timingURL(for: scan), options: .atomic)
        #endif
    }

    private static func describe(_ error: any Error) -> String {
        if let known = error as? ModelServiceError, let text = known.errorDescription {
            return text
        }
        if let known = error as? PortraitServiceError, let text = known.errorDescription {
            return text
        }
        return "Your 3D model couldn’t be built. Try again."
    }
}
