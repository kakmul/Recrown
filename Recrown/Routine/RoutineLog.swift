import Foundation
import Observation

nonisolated extension Treatment {
    /// How often a treatment is something to tick off. It decides where it sits on the
    /// routine page and nothing else: it is not advice on how to use it.
    nonisolated enum Rhythm: Sendable {
        /// Ticked off every day, and counted toward a day being complete.
        case daily
        /// Logged on the days it is done.
        case occasional
        /// Part of the plan, with nothing to log day to day.
        case oneTime
    }

    var rhythm: Rhythm {
        switch self {
        case .minoxidil, .finasteride, .spironolactone, .supplements: .daily
        case .medicatedShampoo, .microneedling, .lightTherapy, .inClinic: .occasional
        case .transplant, .nothing: .oneTime
        }
    }

    var symbol: String {
        switch self {
        case .minoxidil: "drop"
        case .finasteride, .spironolactone: "pills"
        case .supplements: "leaf"
        case .medicatedShampoo: "bubbles.and.sparkles"
        case .microneedling: "wand.and.rays"
        case .lightTherapy: "light.max"
        case .inClinic: "cross.case"
        case .transplant: "scissors"
        case .nothing: "minus"
        }
    }
}

nonisolated extension UserProfile {
    /// The treatments the person uses, in a fixed order, leaving out "nothing yet".
    var activeTreatments: [Treatment] {
        Treatment.allCases.filter { treatments.contains($0) && $0 != .nothing }
    }

    var dailyTreatments: [Treatment] {
        activeTreatments.filter { $0.rhythm == .daily }
    }

    var occasionalTreatments: [Treatment] {
        activeTreatments.filter { $0.rhythm == .occasional }
    }
}

/// What the person ticked off, day by day. Only what they tapped is in here.
nonisolated struct RoutineLog: Codable, Equatable, Sendable {
    /// A day, as "2026-12-22", and what was done on it.
    private(set) var days: [String: Set<Treatment>] = [:]

    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func done(on date: Date, calendar: Calendar = .current) -> Set<Treatment> {
        days[Self.key(for: date, calendar: calendar)] ?? []
    }

    mutating func toggle(_ treatment: Treatment, on date: Date, calendar: Calendar = .current) {
        let key = Self.key(for: date, calendar: calendar)
        var done = days[key] ?? []
        if done.contains(treatment) {
            done.remove(treatment)
        } else {
            done.insert(treatment)
        }
        days[key] = done.isEmpty ? nil : done
    }

    /// The first day anything was ticked off. Nil while the log is empty.
    func firstDay(calendar: Calendar = .current) -> Date? {
        // The keys are zero-padded, so the smallest one is the earliest day.
        guard let parts = days.keys.min()?.split(separator: "-").compactMap({ Int($0) }),
              parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The share of the daily treatments ticked off on a day, 0 to 1. Zero when there are
    /// no daily treatments.
    func fraction(on date: Date, daily: [Treatment], calendar: Calendar = .current) -> Double {
        guard !daily.isEmpty else { return 0 }
        let done = done(on: date, calendar: calendar)
        return Double(daily.filter(done.contains).count) / Double(daily.count)
    }

    /// True when every daily treatment was ticked off that day.
    func isComplete(on date: Date, daily: [Treatment], calendar: Calendar = .current) -> Bool {
        !daily.isEmpty && fraction(on: date, daily: daily, calendar: calendar) >= 1
    }

    /// Complete days in a row, ending today. A today that isn't finished yet doesn't break
    /// the run: it is counted from yesterday until the day is over.
    func streak(daily: [Treatment], today: Date = .now, calendar: Calendar = .current) -> Int {
        guard !daily.isEmpty else { return 0 }
        var day = calendar.startOfDay(for: today)
        if !isComplete(on: day, daily: daily, calendar: calendar) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while count < 3650, isComplete(on: day, daily: daily, calendar: calendar) {
            count += 1
            guard let before = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return count
    }

    /// How many of the last `count` days, today included, were complete.
    func completeDays(inLast count: Int, daily: [Treatment], today: Date = .now, calendar: Calendar = .current) -> Int {
        Self.lastDays(count, today: today, calendar: calendar)
            .filter { isComplete(on: $0, daily: daily, calendar: calendar) }
            .count
    }

    /// The last `count` days, oldest first, ending today.
    static func lastDays(_ count: Int, today: Date = .now, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: today)
        return (0..<max(count, 0)).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: start)
        }
    }
}

/// Keeps the routine log on the device and tells the screens when it changes.
@Observable
final class RoutineStore {
    private static let key = "recrown.routine.v1"

    private(set) var log: RoutineLog
    @ObservationIgnored private let defaults: UserDefaults?

    /// Pass no defaults for a log that lives only as long as the screen, as the sample
    /// screens use.
    init(defaults: UserDefaults? = .standard, log: RoutineLog? = nil) {
        self.defaults = defaults
        if let log {
            self.log = log
        } else if let data = defaults?.data(forKey: Self.key),
                  let saved = try? JSONDecoder().decode(RoutineLog.self, from: data) {
            self.log = saved
        } else {
            self.log = RoutineLog()
        }
    }

    func toggle(_ treatment: Treatment, on date: Date = .now) {
        log.toggle(treatment, on: date)
        guard let defaults, let data = try? JSONEncoder().encode(log) else { return }
        defaults.set(data, forKey: Self.key)
        // The copy in the cloud follows what is saved.
        CloudSync.shared.kick()
    }

    /// Forgets the saved log, for when everything else is cleared too.
    static func clearSaved(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }

    /// The log as it is saved, for the copy kept in the cloud: empty when none is, and nil
    /// when what is there can't be read.
    static func saved(in defaults: UserDefaults = .standard) -> RoutineLog? {
        guard let data = defaults.data(forKey: key) else { return RoutineLog() }
        return try? JSONDecoder().decode(RoutineLog.self, from: data)
    }
}
