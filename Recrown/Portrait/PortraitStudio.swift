import Foundation
import ImageIO
import Observation
import UIKit

/// Has the portraits of a person's first scan drawn, and keeps track of them: two large ones,
/// and a small one of each of the scan's other views.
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
        /// The other views, sized for the row of small pictures.
        var views: [ScanAngle: UIImage] = [:]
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
    /// Scans with a small view that couldn't be drawn in this launch. Its photo stays in its
    /// place, so there is nothing to tell the person.
    @ObservationIgnored private var withoutViews: Set<UUID> = []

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
    /// During the onboarding a new scan takes the place of the first one.
    func drawsNextScan(in store: ScanStore, replacingBaseline: Bool = false) -> Bool {
        isAvailable && (replacingBaseline || store.baseline == nil)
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
        if again {
            withoutViews.remove(scan.id)
        }
        let have = pictures(of: scan)
        guard have.clear == nil || have.fuller == nil || !missingViews(of: scan).isEmpty else { return nil }
        let task = Task {
            // A drawing that is cut off is paid for all the same, so it gets the time iOS
            // allows when the person leaves the app for a moment.
            let stay = UIApplication.shared.beginBackgroundTask(withName: "Portrait")
            // The small views don't wait for the portraits, and neither stops the other.
            async let portraits: Void = drawPortraits(of: scan, in: store)
            async let views: Void = drawViews(of: scan, in: store)
            _ = await (portraits, views)
            jobs[scan.id] = nil
            UIApplication.shared.endBackgroundTask(stay)
        }
        jobs[scan.id] = task
        return task
    }

    /// Stops drawing a scan that is about to be removed, and forgets its pictures.
    func drop(_ scan: Scan) {
        jobs.removeValue(forKey: scan.id)?.cancel()
        statuses[scan.id] = nil
        drawn[scan.id] = nil
        withoutViews.remove(scan.id)
    }

    /// Forgets everything, the agreement included, for when the scans themselves are cleared.
    func reset() {
        for job in jobs.values {
            job.cancel()
        }
        jobs = [:]
        statuses = [:]
        drawn = [:]
        withoutViews = []
        hasAgreed = false
        defaults?.removeObject(forKey: Self.agreedKey)
    }

    // MARK: - One scan

    private func drawPortraits(of scan: Scan, in store: ScanStore) async {
        do {
            // A picture with something behind the person can't stand on the stage, so one is
            // only taken as a cutout.
            let clear = try await picture(.clear, of: scan, in: store, from: Self.photos(for: .clear, of: scan, in: store), read: { PortraitCutout($0) })
            guard let clear else { return }
            drawn[scan.id, default: Pictures()].clear = clear

            // Drawn from the clear portrait, so the two show the same face in the same place.
            let source = file(.clear, of: scan, in: store)
            let fuller = try await picture(.fuller, of: scan, in: store, from: { [try Data(contentsOf: source)] }, read: { PortraitCutout($0) })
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

    /// The scan's other views, one after the other. One that doesn't work out is left for the
    /// next launch: until then its photo is shown.
    private func drawViews(of scan: Scan, in store: ScanStore) async {
        for angle in missingViews(of: scan) {
            guard let look = PortraitLook.view(angle) else { continue }
            do {
                drawn[scan.id, default: Pictures()].views[angle] = try await view(look, of: scan, in: store)
            } catch is CancellationError {
                return
            } catch {
                withoutViews.insert(scan.id)
            }
        }
    }

    /// Tried a second time when the service is only busy, since several pictures are asked for
    /// within a minute.
    private func view(_ look: PortraitLook, of scan: Scan, in store: ScanStore) async throws -> UIImage? {
        let sources = Self.photos(for: look, of: scan, in: store)
        do {
            return try await picture(look, of: scan, in: store, from: sources, read: Self.small)
        } catch PortraitServiceError.busy {
            try await Task.sleep(for: .seconds(20))
            return try await picture(look, of: scan, in: store, from: sources, read: Self.small)
        }
    }

    private func missingViews(of scan: Scan) -> [ScanAngle] {
        guard !withoutViews.contains(scan.id) else { return [] }
        let have = pictures(of: scan).views
        return scan.photos.map(\.angle).filter { PortraitLook.view($0) != nil && have[$0] == nil }
    }

    private nonisolated static func photos(for look: PortraitLook, of scan: Scan, in store: ScanStore) -> @Sendable () throws -> [Data] {
        {
            try look.references
                .filter { angle in scan.photos.contains { $0.angle == angle } }
                .map { try Data(contentsOf: store.photoURL($0, in: scan)) }
        }
    }

    /// A drawn view at the size of the row it is shown in.
    private nonisolated static func small(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return ShotProcessor.thumbnail(source, maxPixel: 600).map { UIImage(cgImage: $0) }
    }

    /// One picture: the one on this phone, or else a new one, if the person agreed to that.
    /// `read` hands back nil for something that can't be used.
    private func picture<Picture: Sendable>(
        _ look: PortraitLook,
        of scan: Scan,
        in store: ScanStore,
        from sources: @escaping @Sendable () throws -> [Data],
        read: @escaping @Sendable (Data) -> Picture?
    ) async throws -> Picture? {
        let file = file(look, of: scan, in: store)
        let kept = await Task.detached(priority: .userInitiated) {
            (try? Data(contentsOf: file)).flatMap(read)
        }.value
        try Task.checkCancellation()
        if let kept { return kept }
        guard hasAgreed, let service else { return nil }

        if look.isLarge {
            statuses[scan.id] = .drawing
        }
        let work = Task.detached(priority: .userInitiated) {
            let data = try await service.portrait(look, from: sources())
            guard let picture = read(data) else { throw PortraitServiceError.unreadable }
            return (data, picture)
        }
        let (data, picture) = try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
        // The scan may have been cleared in the meantime; its folder must not come back.
        try Task.checkCancellation()
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: elsewhere != nil)
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
        return picture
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

nonisolated extension ScanStore {
    /// A portrait drawn from a scan, kept with its photos and removed with them.
    func portraitURL(_ look: PortraitLook, of scan: Scan) -> URL {
        photoURL(.front, in: scan).deletingLastPathComponent().appending(path: "ai-portrait-\(look.rawValue).webp")
    }
}
