import Foundation
import Observation
import UIKit

/// What is in the cloud of one scan.
nonisolated struct ScanMark: Codable, Equatable, Sendable {
    /// The scan's own row is there.
    var hasRow = false
    /// The pictures that are there with their rows, each with what its file was like when it went.
    var sent: [String: String] = [:]
    /// The pictures the service wouldn't take, the same way. They aren't offered again until
    /// the file changes or the app does.
    var refused: [String: String] = [:]

    init(hasRow: Bool = false, sent: [String: String] = [:], refused: [String: String] = [:]) {
        self.hasRow = hasRow
        self.sent = sent
        self.refused = refused
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        hasRow = try values.decodeIfPresent(Bool.self, forKey: .hasRow) ?? false
        sent = try values.decodeIfPresent([String: String].self, forKey: .sent) ?? [:]
        refused = try values.decodeIfPresent([String: String].self, forKey: .refused) ?? [:]
    }
}

/// What the phone remembers about its copy in the cloud, between launches.
nonisolated struct CloudState: Codable, Equatable, Sendable {
    /// When the person agreed to their photos and details being kept in the cloud. Nothing is
    /// sent before that.
    var agreedAt: Date?
    /// Whose copy the marks below are about.
    var person: UUID?
    /// The device and profile rows as they were last written, each in a few characters.
    var device: String?
    var profile: String?
    /// The routine days as they were last written.
    var routine: [String: [String]] = [:]
    /// What is there of each scan, by its id.
    var scans: [String: ScanMark] = [:]
    /// Scans the person deleted, whose copies still have to go.
    var removed: Set<String> = []
    /// True from "Delete all my data" until the copy is gone.
    var isErasing = false
    /// True once the database has been asked to remove the person. Its answer can get lost on
    /// the way: a sign-in that is gone after this went with the copy.
    var askedToForget = false
    /// A copy this phone kept may still be in the cloud, where the phone can no longer reach
    /// it: the sign-in it was kept under went missing before the copy was removed.
    var lost = false
    /// The version of the app the refusals were noted with.
    var version: String?

    init(agreedAt: Date? = nil, isErasing: Bool = false, version: String? = nil) {
        self.agreedAt = agreedAt
        self.isErasing = isErasing
        self.version = version
    }

    /// A later version of the app may remember more: what an older one saved is still read.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        agreedAt = try values.decodeIfPresent(Date.self, forKey: .agreedAt)
        person = try values.decodeIfPresent(UUID.self, forKey: .person)
        device = try values.decodeIfPresent(String.self, forKey: .device)
        profile = try values.decodeIfPresent(String.self, forKey: .profile)
        routine = try values.decodeIfPresent([String: [String]].self, forKey: .routine) ?? [:]
        scans = try values.decodeIfPresent([String: ScanMark].self, forKey: .scans) ?? [:]
        removed = try values.decodeIfPresent(Set<String>.self, forKey: .removed) ?? []
        isErasing = try values.decodeIfPresent(Bool.self, forKey: .isErasing) ?? false
        askedToForget = try values.decodeIfPresent(Bool.self, forKey: .askedToForget) ?? false
        lost = try values.decodeIfPresent(Bool.self, forKey: .lost) ?? false
        version = try values.decodeIfPresent(String.self, forKey: .version)
    }

    /// Forgets what was sent, for a sign-in that has nothing in the cloud yet. Scans deleted
    /// under the earlier one can't be reached any more.
    mutating func startOver(as person: UUID?) {
        self.person = person
        device = nil
        profile = nil
        routine = [:]
        scans = [:]
        removed = []
    }
}

/// Keeps a copy of what the phone holds in the cloud: the answers and the plan, the routine log,
/// and every scan with its photos and the portraits drawn of it. The rows go to Supabase, the
/// pictures to a private bucket behind `WorkerPhotos`.
///
/// The phone stays the working copy. Nothing is read back, and nothing leaves before the person
/// has agreed to it, by taking a scan under the words that say so. Only what they delete
/// themselves is deleted there.
@MainActor
@Observable
final class CloudSync {
    static let shared = make()

    nonisolated enum Outcome: Equatable, Sendable {
        /// Nothing is left to send.
        case done
        /// The cloud couldn't be reached, or wouldn't have it for now: the rest goes later.
        case later
    }

    /// True once the person has agreed to the copy.
    private(set) var hasAgreed: Bool
    /// True when a copy this phone kept may still be in the cloud, out of its reach: the pages
    /// that say where the data is say that too.
    private(set) var hasLostCopy: Bool

    @ObservationIgnored private var state: CloudState {
        didSet {
            if state != oldValue {
                save()
            }
        }
    }
    @ObservationIgnored private let backend: (any CloudBackend)?
    @ObservationIgnored private let photos: (any CloudPhotos)?
    @ObservationIgnored private let store: ScanStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let facts: @MainActor () -> DeviceFacts
    @ObservationIgnored private let now: () -> Date
    /// How long a change waits before it is sent. Changes come in bursts: a few ticks in the
    /// routine, six portraits in a row.
    @ObservationIgnored private let settle: Duration
    /// False for the tests that call `run` themselves, one step at a time.
    @ObservationIgnored private let runsByItself: Bool

    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var retry: Task<Void, Never>?
    /// Something changed while a run was under way.
    @ObservationIgnored private var again = false
    @ObservationIgnored private var failures = 0
    /// Goes up when everything is deleted, so a run from before notices and stops.
    @ObservationIgnored private var era = 0
    @ObservationIgnored private var stay = UIBackgroundTaskIdentifier.invalid

    private static let key = "recrown.cloud.v1"
    /// A run looks at the phone afresh this many times at most.
    private static let rounds = 6
    private static let waits: [Duration] = [.seconds(15), .seconds(60), .seconds(300)]

    /// Pass no backend for a build without a cloud.
    init(
        backend: (any CloudBackend)?,
        photos: (any CloudPhotos)?,
        store: ScanStore = .shared,
        defaults: UserDefaults = .standard,
        facts: @escaping @MainActor () -> DeviceFacts = { .current },
        now: @escaping () -> Date = { .now },
        settle: Duration = .seconds(1),
        runsByItself: Bool = true
    ) {
        self.backend = backend
        self.photos = photos
        self.store = store
        self.defaults = defaults
        self.facts = facts
        self.now = now
        self.settle = settle
        self.runsByItself = runsByItself
        var saved = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(CloudState.self, from: $0) } ?? CloudState()
        // What one version of the app couldn't send, the next may.
        let version = facts().version
        if saved.version != version {
            saved.version = version
            for id in saved.scans.keys {
                saved.scans[id]?.refused = [:]
            }
        }
        state = saved
        hasAgreed = saved.agreedAt != nil
        hasLostCopy = saved.lost
        if backend != nil {
            save()
        }
    }

    /// False for a build that names no cloud: everything stays on the phone.
    var isAvailable: Bool {
        backend != nil && photos != nil
    }

    /// Whether what the phone holds is also kept in the cloud, for the pages that say where it is.
    var keepsCopy: Bool {
        isAvailable && hasAgreed
    }

    /// Said where something is deleted: the copy in the cloud goes once the phone can reach it,
    /// and it is this app that asks for that.
    nonisolated static let offlineNote = "If you’re offline, the cloud copy is removed the next time you open Recrown with a connection, so keep the app until then."

    /// Said where the data is, once a copy has gone out of this phone's reach. Whether it is
    /// still there the phone can't tell, and it can't remove it: that is asked for by email.
    nonisolated static let lostNote = "An earlier copy may still be in Recrown’s cloud storage, where this iPhone can no longer reach it. To have it removed, write to us. The privacy policy says how."

    /// Whether starting a scan into `store` is where the person agrees to the copy, so the
    /// page before it says so.
    func asksToAgree(scanningInto store: ScanStore = .shared) -> Bool {
        isAvailable && !hasAgreed && store.root == self.store.root
    }

    // MARK: - What the app tells it

    /// The person took a scan they started under the words that say their photos and answers
    /// are kept in the cloud.
    func agree() {
        guard isAvailable, !hasAgreed else { return }
        state.agreedAt = now()
        hasAgreed = true
        kick()
    }

    /// Something the phone holds may have changed: what is new is sent, shortly.
    func kick() {
        guard isAvailable, runsByItself else { return }
        guard job == nil else {
            again = true
            return
        }
        retry?.cancel()
        retry = nil
        job = Task { [weak self, settle] in
            try? await Task.sleep(for: settle)
            await self?.work()
        }
    }

    /// The person deleted a scan: its copy goes too.
    func scanRemoved(_ scan: Scan, from store: ScanStore = .shared) {
        guard isAvailable, store.root == self.store.root else { return }
        let id = CloudRows.id(scan.id)
        // Nothing of a scan that was never sent is in the cloud.
        guard state.scans[id] != nil else { return }
        var next = state
        next.scans[id] = nil
        next.removed.insert(id)
        state = next
        kick()
    }

    /// "Delete all my data": the copy goes too, as soon as it can be reached, and nothing more
    /// is sent until the person agrees again.
    func eraseEverything() {
        guard isAvailable else { return }
        era += 1
        var next = CloudState(isErasing: true, version: state.version)
        // Whose copy has to go, how far that got, and what was out of reach before.
        next.person = state.person
        next.askedToForget = state.isErasing && state.askedToForget
        next.lost = state.lost
        state = next
        hasAgreed = false
        kick()
    }

    // MARK: - Running

    private func work() async {
        // An upload that is under way gets the time iOS allows when the person leaves the app.
        stay = UIApplication.shared.beginBackgroundTask(withName: "Cloud copy") { [weak self] in
            MainActor.assumeIsolated {
                // Time is up: it stops here and picks up at the next chance.
                self?.job?.cancel()
                self?.endStay()
            }
        }
        var outcome = Outcome.done
        repeat {
            again = false
            outcome = await run()
        } while again && outcome == .done && !Task.isCancelled
        job = nil
        endStay()

        guard outcome == .later else {
            failures = 0
            return
        }
        failures += 1
        let wait = Self.waits[min(failures, Self.waits.count) - 1]
        retry = Task { [weak self] in
            try? await Task.sleep(for: wait)
            guard !Task.isCancelled, let self else { return }
            self.retry = nil
            self.kick()
        }
    }

    /// Waits until nothing is being sent any more. For the tests.
    func settled() async {
        while let job {
            await job.value
        }
    }

    private func endStay() {
        guard stay != .invalid else { return }
        UIApplication.shared.endBackgroundTask(stay)
        stay = .invalid
    }

    /// Sends what is new and removes what was deleted, until nothing is left to do.
    func run() async -> Outcome {
        guard let backend, let photos else { return .done }
        /// What the cloud wouldn't have, or the phone couldn't read, in this run.
        var setAside: Set<Item> = []
        /// Whether the sign-in still stands, once the service that knows has been asked.
        var stands: Bool?
        func signInStands() async throws -> Bool {
            if let stands { return stands }
            do {
                try await backend.renew()
                stands = true
            } catch CloudFailure.signedOut {
                stands = false
            }
            return stands ?? false
        }

        // Each round looks at the phone afresh, since it changes while things are sent.
        for _ in 0..<Self.rounds {
            do {
                let items = try await plan(backend).filter { item in
                    // A picture hangs on its scan's row.
                    !setAside.contains(item) && !(item.pictureOf.map { setAside.contains(.scan($0)) } ?? false)
                }
                if items.isEmpty { return .done }
                for item in items {
                    let turn = era
                    do {
                        try await carryOut(item, backend, photos)
                    } catch CloudFailure.refused {
                        // Turned down for good, unless it is the sign-in that has gone.
                        guard try await signInStands() else { throw CloudFailure.signedOut }
                        // Nothing may go before everything of the earlier sign-in is gone.
                        if item == .erase { return .later }
                        setAside.insert(item)
                        if era == turn {
                            noteRefusal(of: item)
                        }
                    } catch is Unreadable {
                        setAside.insert(item)
                    }
                }
            } catch is Superseded {
                continue
            } catch CloudFailure.signedOut {
                do {
                    // If the sign-in stands, whoever turned it down is in trouble.
                    if try await signInStands() { return .later }
                } catch {
                    return .later
                }
                await backend.signOut()
                if state.isErasing {
                    // Where the database had been asked, what was to be removed went with the
                    // person. Otherwise it is still there, and nothing reaches it any more.
                    if state.person != nil, !state.askedToForget {
                        noteLostCopy()
                    }
                    // Someone who has agreed again since then stays agreed, under a sign-in
                    // of its own.
                    finishErasing()
                    stands = nil
                    continue
                }
                // The sign-in is gone, from the phone or from the cloud. What was kept under it
                // may still be there. Nothing is sent under a new sign-in before the person has
                // agreed again.
                era += 1
                let lost = state.lost || state.person != nil
                var next = CloudState(version: state.version)
                next.lost = lost
                state = next
                hasAgreed = false
                hasLostCopy = lost
                return .done
            } catch {
                return .later
            }
        }
        return .done
    }

    // MARK: - What there is to do

    private nonisolated enum Item: Hashable {
        case erase
        case removeScan(String)
        case device
        case profile
        case routine
        case scan(String)
        case photo(scan: String, angle: ScanAngle)
        case portrait(scan: String, look: PortraitLook)

        /// The scan a picture is of.
        var pictureOf: String? {
            switch self {
            case .photo(let scan, _), .portrait(let scan, _): scan
            default: nil
            }
        }
    }

    /// The phone changed under a step, which has nothing to finish any more.
    private nonisolated struct Superseded: Error {}
    /// A file couldn't be read, as while the phone is locked. It goes another time.
    private nonisolated struct Unreadable: Error {}

    private func check(_ turn: Int) throws {
        try Task.checkCancellation()
        guard era == turn else { throw Superseded() }
    }

    /// Everything that isn't in the cloud as the phone has it, in the order it goes.
    private func plan(_ backend: any CloudBackend) async throws -> [Item] {
        if state.isErasing { return [.erase] }
        guard state.agreedAt != nil else { return [] }

        let turn = era
        let person: UUID
        if state.person == nil {
            // Just agreed: the sign-in the phone has kept, or a new one.
            person = try await backend.signIn()
        } else if let kept = try await backend.person() {
            person = kept
        } else {
            // A sign-in that has gone is not replaced behind the person's back.
            throw CloudFailure.signedOut
        }
        try check(turn)
        if state.person != person {
            if state.person != nil {
                // The marks are about a copy kept under another sign-in than the phone has.
                noteLostCopy()
            }
            state.startOver(as: person)
        }

        var items = state.removed.sorted().map(Item.removeScan)
        if state.device != CloudRows.digest(deviceRow(person)) {
            items.append(.device)
        }
        if let profile = ProfileStore.load(from: defaults),
           state.profile != CloudRows.digest(CloudRows.profile(profile, person: person)) {
            items.append(.profile)
        }
        // A log that can't be read says nothing about what was ticked off.
        if let log = RoutineStore.saved(in: defaults), CloudRows.routine(log) != state.routine {
            items.append(.routine)
        }
        for scan in store.all() {
            let id = CloudRows.id(scan.id)
            guard !state.removed.contains(id) else { continue }
            let mark = state.scans[id] ?? ScanMark()
            if !mark.hasRow {
                items.append(.scan(id))
            }
            for photo in scan.photos where Self.isDue(store.photoURL(photo.angle, in: scan), as: CloudRows.fileName(photo.angle), mark) {
                items.append(.photo(scan: id, angle: photo.angle))
            }
            for look in PortraitLook.allCases where Self.isDue(store.portraitURL(look, of: scan), as: CloudRows.fileName(look), mark) {
                items.append(.portrait(scan: id, look: look))
            }
        }
        return items
    }

    private func carryOut(_ item: Item, _ backend: any CloudBackend, _ photos: any CloudPhotos) async throws {
        let turn = era
        switch item {
        case .erase:
            // Only what this phone is still signed in to can be removed, and nothing else is theirs.
            if let person = try await backend.person() {
                try await photos.removeEverything(token: backend.token())
                try check(turn)
                state.askedToForget = true
                try await backend.removeEverything()
                await backend.signOut()
                try check(turn)
                if let owed = state.person, owed != person {
                    // What went was the copy of the sign-in the phone has. The one its marks
                    // were about is another.
                    noteLostCopy()
                }
            } else {
                try check(turn)
                if state.person != nil, !state.askedToForget {
                    // A copy was kept, and there is no sign-in left to remove it with.
                    noteLostCopy()
                }
            }
            finishErasing()

        case .removeScan(let id):
            if let scan = UUID(uuidString: id) {
                try await photos.removeScan(scan, token: backend.token())
                try await backend.removeScan(scan)
                try check(turn)
            }
            state.removed.remove(id)

        case .device:
            guard let person = state.person else { return }
            let row = deviceRow(person)
            try await backend.write([row], to: .devices)
            try check(turn)
            state.device = CloudRows.digest(row)

        case .profile:
            guard let person = state.person, let profile = ProfileStore.load(from: defaults) else { return }
            let row = CloudRows.profile(profile, person: person)
            try await backend.write([row], to: .profiles)
            try check(turn)
            state.profile = CloudRows.digest(row)

        case .routine:
            guard let person = state.person, let log = RoutineStore.saved(in: defaults) else { return }
            let days = CloudRows.routine(log)
            let changed = days.filter { state.routine[$0.key] != $0.value }.sorted { $0.key < $1.key }
            for part in changed.chunked(by: 500) {
                try await backend.write(part.map { CloudRows.routineDay($0.key, treatments: $0.value, person: person) }, to: .routineDays)
                try check(turn)
                var next = state
                for day in part {
                    next.routine[day.key] = day.value
                }
                state = next
            }
            // A day with nothing ticked off any more is not kept.
            let gone = state.routine.keys.filter { days[$0] == nil }.sorted()
            for part in gone.chunked(by: 100) {
                try await backend.removeRoutineDays(part)
                try check(turn)
                var next = state
                for day in part {
                    next.routine[day] = nil
                }
                state = next
            }

        case .scan(let id):
            // Deleted since it was listed: then nothing of it must go.
            guard let person = state.person, let scan = scan(id) else { return }
            // Noted first, so a scan that is deleted while this is under way is removed again.
            if state.scans[id] == nil {
                state.scans[id] = ScanMark()
            }
            try await backend.write([CloudRows.scan(scan, person: person)], to: .scans)
            try check(turn)
            state.scans[id]?.hasRow = true

        case .photo(let id, let angle):
            guard let scan = scan(id), let photo = scan.photos.first(where: { $0.angle == angle }) else { return }
            try await send(store.photoURL(angle, in: scan), as: CloudRows.fileName(angle), of: scan, to: .scanPhotos, backend, photos) {
                CloudRows.photo(photo, picture: $0, of: scan, person: $1)
            }

        case .portrait(let id, let look):
            guard let scan = scan(id) else { return }
            try await send(store.portraitURL(look, of: scan), as: CloudRows.fileName(look), of: scan, to: .portraits, backend, photos) {
                CloudRows.portrait(look, picture: $0, of: scan, person: $1)
            }
        }
    }

    /// Sends one picture of a scan, and then the row that describes it.
    private func send(
        _ file: URL,
        as name: String,
        of scan: Scan,
        to table: CloudTable,
        _ backend: any CloudBackend,
        _ photos: any CloudPhotos,
        row: (Data, UUID) -> CloudRow
    ) async throws {
        let turn = era
        let id = CloudRows.id(scan.id)
        // A picture hangs on its scan's row. One whose scan was deleted has no mark any more.
        guard let person = state.person, state.scans[id]?.hasRow == true, let stamp = Self.stamp(of: file) else { return }

        let picture = await Task.detached(priority: .utility) {
            try? Data(contentsOf: file)
        }.value
        try check(turn)
        guard let picture, !picture.isEmpty else { throw Unreadable() }

        do {
            try await photos.save(picture, as: name, scan: scan.id, token: backend.token())
        } catch CloudFailure.refused {
            // Not a picture the service takes. It isn't offered again as it is.
            try check(turn)
            state.scans[id]?.refused[name] = stamp
            return
        }
        try check(turn)
        guard state.scans[id] != nil else { return }

        try await backend.write([row(picture, person)], to: table)
        try check(turn)
        guard var mark = state.scans[id] else { return }
        mark.sent[name] = stamp
        mark.refused[name] = nil
        state.scans[id] = mark
    }

    /// A picture whose row the database turned down is in the bucket without one. It isn't sent
    /// again as it is, or it would go, and be turned down, every time the app is opened.
    private func noteRefusal(of item: Item) {
        let file: (scan: String, name: String, url: URL)?
        switch item {
        case .photo(let id, let angle):
            file = scan(id).map { (id, CloudRows.fileName(angle), store.photoURL(angle, in: $0)) }
        case .portrait(let id, let look):
            file = scan(id).map { (id, CloudRows.fileName(look), store.portraitURL(look, of: $0)) }
        default:
            file = nil
        }
        guard let file, let stamp = Self.stamp(of: file.url), state.scans[file.scan] != nil else { return }
        state.scans[file.scan]?.refused[file.name] = stamp
    }

    private func noteLostCopy() {
        state.lost = true
        hasLostCopy = true
    }

    /// "Delete all my data" has done what it could. The next agreement starts a copy of its own.
    private func finishErasing() {
        var next = state
        next.isErasing = false
        next.askedToForget = false
        next.person = nil
        state = next
    }

    private func scan(_ id: String) -> Scan? {
        UUID(uuidString: id).flatMap(store.scan)
    }

    private func deviceRow(_ person: UUID) -> CloudRow {
        CloudRows.device(facts(), flags: AppFlags(defaults), agreedAt: state.agreedAt, person: person)
    }

    /// Whether a picture is on the phone and not in the cloud as it is.
    private static func isDue(_ file: URL, as name: String, _ mark: ScanMark) -> Bool {
        guard let stamp = stamp(of: file) else { return false }
        return mark.sent[name] != stamp && mark.refused[name] != stamp
    }

    /// What a file is like without reading it: its size and when it was written. Nil when it
    /// isn't there.
    private static func stamp(of file: URL) -> String? {
        guard let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
              let size = values.fileSize, size > 0 else { return nil }
        let written = values.contentModificationDate?.timeIntervalSince1970 ?? 0
        return "\(size)-\(Int((written * 1000).rounded()))"
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.key)
    }

    private static func make() -> CloudSync {
        // The unit tests run inside the app. Its own copy sends nothing from there.
        let isTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
        guard !isTest, let config = CloudConfig.current else {
            return CloudSync(backend: nil, photos: nil)
        }
        return CloudSync(backend: SupabaseBackend(config: config), photos: WorkerPhotos(baseURL: config.photos))
    }
}

private nonisolated extension Array {
    func chunked(by size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
