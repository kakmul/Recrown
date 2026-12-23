import CryptoKit
import Foundation
import ImageIO
import UIKit

/// One value of a row, as it is written to the database.
nonisolated enum CloudValue: Encodable, Equatable, Sendable {
    case text(String)
    case number(Double)
    case whole(Int)
    case flag(Bool)
    case list([String])
    case null

    init(_ text: String?) {
        self = text.map(Self.text) ?? .null
    }

    /// A measurement. One that isn't a number can't be written, and is left empty.
    init(_ number: Double?) {
        self = number.flatMap { $0.isFinite ? .number($0) : nil } ?? .null
    }

    init(_ whole: Int?) {
        self = whole.map(Self.whole) ?? .null
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .text(let text): try container.encode(text)
        case .number(let number): try container.encode(number)
        case .whole(let whole): try container.encode(whole)
        case .flag(let flag): try container.encode(flag)
        case .list(let list): try container.encode(list)
        case .null: try container.encodeNil()
        }
    }
}

/// A row, with every column named. An answer that isn't there is written as null rather than
/// left out, so one that was taken back on the phone is taken back in the cloud too.
typealias CloudRow = [String: CloudValue]

/// The tables of `supabase/migrations`.
nonisolated enum CloudTable: String, CaseIterable, Sendable {
    case devices
    case profiles
    case scans
    case scanPhotos = "scan_photos"
    case portraits
    case routineDays = "routine_days"

    /// The columns that tell one row from another, so a row can be written over itself. Each
    /// starts with the person: a phone that comes back as someone new writes its scans again
    /// under the same ids, next to the rows its earlier sign-in left behind.
    var key: String {
        switch self {
        case .devices, .profiles: "user_id"
        case .scans: "user_id,id"
        case .scanPhotos: "user_id,scan_id,angle"
        case .portraits: "user_id,scan_id,look"
        case .routineDays: "user_id,day"
        }
    }
}

/// What the app says about the phone it runs on, for telling which version wrote a row.
nonisolated struct DeviceFacts: Equatable, Sendable {
    /// "iPhone17,2"
    var model: String
    var osVersion: String
    var appVersion: String
    var appBuild: String
    var timeZone: String
    /// True for a build run from Xcode, whose rows are test data.
    var isDebug: Bool

    /// "1.0 (2)"
    var version: String {
        "\(appVersion) (\(appBuild))"
    }

    @MainActor
    static var current: DeviceFacts {
        let info = Bundle.main.infoDictionary
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        return DeviceFacts(
            model: model,
            osVersion: UIDevice.current.systemVersion,
            appVersion: info?["CFBundleShortVersionString"] as? String ?? "",
            appBuild: info?["CFBundleVersion"] as? String ?? "",
            timeZone: TimeZone.current.identifier,
            isDebug: isDebug
        )
    }

    private static var model: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return "Simulator \(simulated)"
        }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

/// What the app remembers besides the profile, read from where each is kept.
nonisolated struct AppFlags: Equatable, Sendable {
    /// The keys of the two the app's first page keeps.
    static let onboardedKey = "recrown.hasOnboarded"
    static let seenRatingKey = "recrown.hasSeenRating"

    var hasOnboarded = false
    var hasSeenRating = false
    var agreedToPortraits = false

    init(hasOnboarded: Bool = false, hasSeenRating: Bool = false, agreedToPortraits: Bool = false) {
        self.hasOnboarded = hasOnboarded
        self.hasSeenRating = hasSeenRating
        self.agreedToPortraits = agreedToPortraits
    }

    init(_ defaults: UserDefaults) {
        hasOnboarded = defaults.bool(forKey: Self.onboardedKey)
        hasSeenRating = defaults.bool(forKey: Self.seenRatingKey)
        agreedToPortraits = defaults.bool(forKey: PortraitStudio.agreedKey)
    }
}

/// Turns what the phone keeps into rows. Only what is stored goes in: everything the app works
/// out (the baseline, a scan's number, streaks, due dates) is worked out again from these.
nonisolated enum CloudRows {
    /// A user or scan id the way the database and the bucket spell it.
    static func id(_ id: UUID) -> String {
        id.uuidString.lowercased()
    }

    /// A row in a few characters, for telling whether it has changed since it was written.
    static func digest(_ row: CloudRow) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = (try? encoder.encode(row)) ?? Data()
        return SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    static func device(_ facts: DeviceFacts, flags: AppFlags, agreedAt: Date?, person: UUID) -> CloudRow {
        [
            "user_id": .text(id(person)),
            "onboarded": .flag(flags.hasOnboarded),
            "seen_rating": .flag(flags.hasSeenRating),
            "portraits_agreed": .flag(flags.agreedToPortraits),
            "storage_agreed_at": CloudValue(agreedAt.map(CloudDate.text)),
            "model": .text(short(facts.model, 40)),
            "os_version": .text(short(facts.osVersion, 20)),
            "app_version": .text(short(facts.appVersion, 20)),
            "app_build": .text(short(facts.appBuild, 20)),
            "time_zone": .text(short(facts.timeZone, 64)),
            "debug_build": .flag(facts.isDebug),
        ]
    }

    static func profile(_ profile: UserProfile, person: UUID) -> CloudRow {
        [
            "user_id": .text(id(person)),
            "name": .text(short(profile.firstName, 80)),
            "gender": CloudValue(profile.gender?.rawValue),
            "age": CloudValue(profile.age?.rawValue),
            "concerns": .list(profile.concerns.map(\.rawValue).sorted()),
            "zones": .list(profile.zones.map(\.rawValue).sorted()),
            "zones_unsure": .flag(profile.zonesUnsure),
            "duration": CloudValue(profile.duration?.rawValue),
            "family_history": CloudValue(profile.familyHistory?.rawValue),
            "treatments": .list(profile.treatments.map(\.rawValue).sorted()),
            "goal": CloudValue(profile.goal?.rawValue),
            "cadence": CloudValue(profile.cadence?.rawValue),
            "reminders_enabled": .flag(profile.remindersEnabled),
            "hair_type": CloudValue(profile.hairType?.rawValue),
            "hair_length": CloudValue(profile.hairLength?.rawValue),
            "shedding": CloudValue(profile.shedding?.rawValue),
            "scalp_feel": .list(profile.scalpFeel.map(\.rawValue).sorted()),
            "wash_rhythm": CloudValue(profile.washRhythm?.rawValue),
            "styling": .list(profile.styling.map(\.rawValue).sorted()),
            "stress": CloudValue(profile.stress?.rawValue),
            "check_habit": CloudValue(profile.checkHabit?.rawValue),
            "mindshare": CloudValue(profile.mindshare?.rawValue),
            "tracking_span": CloudValue(profile.trackingSpan?.rawValue),
            "started_at": .text(CloudDate.text(profile.createdAt)),
        ]
    }

    static func scan(_ scan: Scan, person: UUID) -> CloudRow {
        [
            "id": .text(id(scan.id)),
            "user_id": .text(id(person)),
            "taken_at": .text(CloudDate.text(scan.date)),
        ]
    }

    /// One view of a scan. `picture` is the file as it was sent.
    static func photo(_ photo: ScanPhoto, picture: Data, of scan: Scan, person: UUID) -> CloudRow {
        let size = pixelSize(of: picture)
        return [
            "scan_id": .text(id(scan.id)),
            "angle": .text(photo.angle.rawValue),
            "user_id": .text(id(person)),
            "highlights": CloudValue(photo.quality?.highlights),
            "clipped": CloudValue(photo.quality?.clipped),
            "sharpness": CloudValue(photo.quality?.sharpness),
            "width": CloudValue(size?.width),
            "height": CloudValue(size?.height),
            "bytes": .whole(picture.count),
        ]
    }

    static func portrait(_ look: PortraitLook, picture: Data, of scan: Scan, person: UUID) -> CloudRow {
        [
            "scan_id": .text(id(scan.id)),
            "look": .text(look.rawValue),
            "user_id": .text(id(person)),
            "bytes": .whole(picture.count),
        ]
    }

    static func routineDay(_ day: String, treatments: [String], person: UUID) -> CloudRow {
        [
            "user_id": .text(id(person)),
            "day": .text(day),
            "treatments": .list(treatments),
        ]
    }

    /// The routine log as the days the database keeps: each on the Gregorian calendar, with what
    /// was ticked off on it in a fixed order. A day the phone can't place is left out.
    static func routine(_ log: RoutineLog, calendar: Calendar = .current) -> [String: [String]] {
        var days: [String: Set<String>] = [:]
        for (key, done) in log.days where !done.isEmpty {
            guard let day = CloudDate.day(key, calendar: calendar) else { continue }
            days[day, default: []].formUnion(done.map(\.rawValue))
        }
        return days.mapValues { $0.sorted() }
    }

    /// The names the pictures of a scan have, on the phone and in the bucket alike.
    static func fileName(_ angle: ScanAngle) -> String {
        "\(angle.rawValue).jpg"
    }

    static func fileName(_ look: PortraitLook) -> String {
        "ai-portrait-\(look.rawValue).webp"
    }

    /// Text no longer than a column takes. The database counts characters the way Unicode does.
    private static func short(_ text: String, _ most: Int) -> String {
        guard text.unicodeScalars.count > most else { return text }
        return String(String.UnicodeScalarView(text.unicodeScalars.prefix(most)))
    }

    private static func pixelSize(of picture: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(picture as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0 else { return nil }
        return (width, height)
    }
}

/// Dates the way the database reads them.
nonisolated enum CloudDate {
    /// A moment, to the microsecond, which is as fine as the database keeps it.
    static func text(_ date: Date) -> String {
        let seconds = date.timeIntervalSince1970
        var whole = seconds.rounded(.down)
        var micros = Int(((seconds - whole) * 1_000_000).rounded())
        if micros >= 1_000_000 {
            whole += 1
            micros = 0
        }
        // "2026-12-23T10:15:30Z"
        let second = Date(timeIntervalSince1970: whole).formatted(.iso8601)
        return String(second.dropLast()) + String(format: ".%06dZ", micros)
    }

    /// A day of the routine log on the Gregorian calendar. The log names its days in the phone's
    /// own calendar, which on some phones counts the years differently ("2569-12-23"). Nil for
    /// a key that names no day this app could have logged.
    static func day(_ key: String, calendar: Calendar = .current) -> String? {
        let texts = key.split(separator: "-", omittingEmptySubsequences: false)
        guard texts.count == 3, texts.allSatisfy({ !$0.isEmpty && $0.count <= 4 && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }) else {
            return nil
        }
        let parts = texts.compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let named = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        // A calendar makes the next real day of one that doesn't exist, so that is asked first.
        if named.isValidDate(in: calendar), let date = calendar.date(from: named) {
            let day = gregorian.dateComponents([.year, .month, .day], from: date)
            if isPlausible(day) { return dayText(day) }
        }
        // The phone's calendar may have been changed since: a key that reads as a Gregorian day is one.
        return isPlausible(named) && named.isValidDate(in: gregorian) ? dayText(named) : nil
    }

    private static func isPlausible(_ day: DateComponents) -> Bool {
        guard let year = day.year, let month = day.month, let date = day.day else { return false }
        return (2020...2200).contains(year) && (1...12).contains(month) && (1...31).contains(date)
    }

    private static func dayText(_ day: DateComponents) -> String {
        String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    }
}
