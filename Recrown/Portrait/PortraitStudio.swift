import Foundation
import Observation
import UIKit

/// Has the two portraits of a person's first scan drawn, and keeps track of them.
///
/// The photos are sent as soon as that scan is saved, and only if the person agreed: the page
/// before the scan says who gets them, right above the button that starts it. Each picture is drawn once and kept in the
/// scan's folder, since every drawing is paid for: only one that failed is asked for again.
/// Later scans get no portraits, so what this costs doesn't grow with use.
@Observable
final class PortraitStudio {
    enum Status: Equatable {
        /// Nothing is being drawn.
        case idle
        case drawing
        /// What went wrong, worded for the person.
        case failed(String)
    }

    /// The portraits of one scan that are there so far.
    struct Pictures: Equatable {
        var clear: PortraitCutout?
        var fuller: PortraitCutout?
    }

    static let shared = make()

    /// True once the person has started a scan, or asked for a portrait, below the words that
    /// say where the photos go.
    private(set) var hasAgreed: Bool
    private(set) var statuses: [UUID: Status] = [:]
    private var drawn: [UUID: Pictures] = [:]

    @ObservationIgnored private let service: (any PortraitService)?
    /// Where the agreement is kept. Nil keeps it for this launch only.
    @ObservationIgnored private let defaults: UserDefaults?
    /// Keeps the pictures somewhere other than the scan's own folder: for the stand-in
    /// service, whose pictures are not of the person and must never be taken for theirs.
    @ObservationIgnored private let elsewhere: URL?
    @ObservationIgnored private var jobs: [UUID: Task<Void, Never>] = [:]

    private static let agreedKey = "recrown.agreedToPortraits"

    init(service: (any PortraitService)?, defaults: UserDefaults? = nil, elsewhere: URL? = nil) {
        self.service = service
        self.defaults = defaults
        self.elsewhere = elsewhere
        hasAgreed = defaults?.bool(forKey: Self.agreedKey) ?? false
    }

    /// False when this build has no picture service. Nothing about portraits shows then.
    var isAvailable: Bool {
        service != nil
    }

    /// Whether the next scan is the one whose photos are sent, so the page before it says so.
    func drawsNextScan(in store: ScanStore) -> Bool {
        isAvailable && store.baseline == nil
    }

    /// Portraits are drawn of the first scan only.
    func covers(_ scan: Scan, in store: ScanStore) -> Bool {
        isAvailable && store.baseline?.id == scan.id
    }

    func pictures(of scan: Scan?) -> Pictures {
        scan.flatMap { drawn[$0.id] } ?? Pictures()
    }

    func status(of scan: Scan?) -> Status {
        scan.flatMap { statuses[$0.id] } ?? .idle
    }

    func agree() {
        hasAgreed = true
        defaults?.set(true, forKey: Self.agreedKey)
    }

    /// Brings back the portraits that were drawn before, and has the missing ones drawn if the
    /// person agreed to it. Something that went wrong isn't tried again by itself in the same
    /// launch; `again` is the person asking for it.
    @discardableResult
    func prepare(_ scan: Scan, in store: ScanStore = .shared, again: Bool = false) -> Task<Void, Never>? {
        guard covers(scan, in: store) else { return nil }
        if let running = jobs[scan.id] { return running }
        if case .failed = status(of: scan), !again { return nil }
        let have = pictures(of: scan)
        guard have.clear == nil || have.fuller == nil else { return nil }
        let task = Task {
            // A drawing that is cut off is paid for all the same, so it gets the time iOS
            // allows when the person leaves the app for a moment.
            let stay = UIApplication.shared.beginBackgroundTask(withName: "Portrait")
            await run(scan, in: store)
            jobs[scan.id] = nil
            UIApplication.shared.endBackgroundTask(stay)
        }
        jobs[scan.id] = task
        return task
    }

    /// Forgets everything, the agreement included, for when the scans themselves are cleared.
    func reset() {
        for job in jobs.values {
            job.cancel()
        }
        jobs = [:]
        statuses = [:]
        drawn = [:]
        hasAgreed = false
        defaults?.removeObject(forKey: Self.agreedKey)
    }

    // MARK: - One scan

    private func run(_ scan: Scan, in store: ScanStore) async {
        do {
            let clear = try await picture(.clear, of: scan, in: store) {
                try ScanAngle.portraitReferences
                    .filter { angle in scan.photos.contains { $0.angle == angle } }
                    .map { try Data(contentsOf: store.photoURL($0, in: scan)) }
            }
            guard let clear else { return }
            drawn[scan.id, default: Pictures()].clear = clear

            // Drawn from the clear portrait, so the two show the same face in the same place.
            let source = file(.clear, of: scan, in: store)
            let fuller = try await picture(.fuller, of: scan, in: store) {
                [try Data(contentsOf: source)]
            }
            drawn[scan.id, default: Pictures()].fuller = fuller?.framed(like: clear)
            statuses[scan.id] = .idle
        } catch is CancellationError {
            // Cleared while it was running: there is nothing to say about it any more.
        } catch {
            statuses[scan.id] = .failed(
                (error as? PortraitServiceError)?.errorDescription ?? "Your photos couldn’t be read."
            )
        }
    }

    /// One picture: the one on this phone, or else a new one, if the person agreed to that.
    private func picture(
        _ look: PortraitLook,
        of scan: Scan,
        in store: ScanStore,
        from sources: @escaping @Sendable () throws -> [Data]
    ) async throws -> PortraitCutout? {
        let file = file(look, of: scan, in: store)
        let kept = await Task.detached(priority: .userInitiated) {
            (try? Data(contentsOf: file)).flatMap(PortraitCutout.init)
        }.value
        try Task.checkCancellation()
        if let kept { return kept }
        guard hasAgreed, let service else { return nil }

        statuses[scan.id] = .drawing
        let work = Task.detached(priority: .userInitiated) {
            let data = try await service.portrait(look, from: sources())
            // A picture with something behind the person can't stand on the stage.
            guard let cutout = PortraitCutout(data) else { throw PortraitServiceError.unreadable }
            return (data, cutout)
        }
        let (data, cutout) = try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
        // The scan may have been cleared in the meantime; its folder must not come back.
        try Task.checkCancellation()
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: elsewhere != nil)
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
        return cutout
    }

    private func file(_ look: PortraitLook, of scan: Scan, in store: ScanStore) -> URL {
        elsewhere?.appending(path: "\(scan.id.uuidString)-\(look.rawValue).webp") ?? store.portraitURL(look, of: scan)
    }

    private static func make() -> PortraitStudio {
        #if DEBUG
        if let stand = SamplePortraits.asked {
            let folder = FileManager.default.temporaryDirectory.appending(path: "SamplePortraits", directoryHint: .isDirectory)
            try? FileManager.default.removeItem(at: folder)
            let studio = PortraitStudio(service: stand, elsewhere: folder)
            if UserDefaults.standard.bool(forKey: "mockPortraitAgreed") {
                studio.agree()
            }
            return studio
        }
        #endif
        return PortraitStudio(service: PortraitConfiguration.service(), defaults: .standard)
    }
}

nonisolated extension ScanAngle {
    /// The photos a portrait is drawn from: the front leads, and the others are there to go
    /// by. The back shows nothing of what a portrait shows, so it isn't sent.
    static let portraitReferences: [ScanAngle] = [.front, .left, .right, .top]
}

nonisolated extension ScanStore {
    /// A portrait drawn from a scan, kept with its photos and removed with them.
    func portraitURL(_ look: PortraitLook, of scan: Scan) -> URL {
        photoURL(.front, in: scan).deletingLastPathComponent().appending(path: "ai-portrait-\(look.rawValue).webp")
    }
}
