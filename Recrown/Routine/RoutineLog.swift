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
        case .minoxidil, .finasteride, .spironolactone, .supplements, .looseStyle, .noHeat: .daily
        // Washing is daily for someone who washes every day: see `UserProfile.dailyTreatments`.
        case .medicatedShampoo, .microneedling, .lightTherapy, .inClinic, .wash: .occasional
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
        case .wash: "shower"
        case .looseStyle: "comb"
        case .noHeat: "wind"
        }
    }
}

nonisolated extension UserProfile {
    /// The treatments the person uses, in a fixed order, leaving out "nothing yet".
    var activeTreatments: [Treatment] {
        Treatment.allCases.filter { treatments.contains($0) && $0 != .nothing }
    }

    /// Whether washing is an everyday thing for this person, and so part of a complete day.
    private var washesDaily: Bool {
        WashPlan(profile: self).interval == 1
    }

    var dailyTreatments: [Treatment] {
        activeTreatments.filter { $0.rhythm == .daily || ($0 == .wash && washesDaily) }
    }

    var occasionalTreatments: [Treatment] {
        activeTreatments.filter { $0.rhythm == .occasional && !($0 == .wash && washesDaily) }
    }
}

/// What there is to tick off on a given day: the everyday items, and washing on the days
/// it is due. A day is complete when everything on its own list is ticked off.
nonisolated struct RoutinePlan: Equatable, Sendable {
    /// Ticked off every day.
    let daily: [Treatment]
    /// The rhythm washing follows when it isn't an everyday thing. Nil when washing is
    /// part of `daily`, or not in the routine.
    let wash: WashPlan?

    init(daily: [Treatment], wash: WashPlan? = nil) {
        self.daily = daily
        self.wash = wash
    }

    init(profile: UserProfile) {
        daily = profile.dailyTreatments
        wash = profile.occasionalTreatments.contains(.wash) ? WashPlan(profile: profile) : nil
    }

    /// True when no day has anything on its list.
    var isEmpty: Bool {
        daily.isEmpty && wash == nil
    }

    /// The list of a day. Washing is on it on a day it is its turn, and on a day it was
    /// ticked off anyway, so an early wash shows where it was done.
    func items(on date: Date, log: RoutineLog, calendar: Calendar = .current) -> [Treatment] {
        guard let wash else { return daily }
        let washed = log.done(on: date, calendar: calendar).contains(.wash)
        return washed || wash.isDue(on: date, log: log, calendar: calendar) ? daily + [.wash] : daily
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

    /// The last day before `date` on which a treatment was ticked off. Nil when there is none.
    func lastDay(of treatment: Treatment, before date: Date, calendar: Calendar = .current) -> Date? {
        let limit = Self.key(for: date, calendar: calendar)
        // The keys are zero-padded, so they sort the way the days do.
        let earlier = days.filter { $0.key < limit && $0.value.contains(treatment) }
        return earlier.keys.max().flatMap { Self.date(for: $0, calendar: calendar) }
    }

    /// The first day anything was ticked off. Nil while the log is empty.
    func firstDay(calendar: Calendar = .current) -> Date? {
        // The keys are zero-padded, so the smallest one is the earliest day.
        days.keys.min().flatMap { Self.date(for: $0, calendar: calendar) }
    }

    private static func date(for key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The share of a day's list that was ticked off, 0 to 1. Nil on a day with nothing
    /// on its list.
    func fraction(on date: Date, plan: RoutinePlan, calendar: Calendar = .current) -> Double? {
        let items = plan.items(on: date, log: self, calendar: calendar)
        guard !items.isEmpty else { return nil }
        let done = done(on: date, calendar: calendar)
        return Double(items.filter(done.contains).count) / Double(items.count)
    }

    /// True when everything on a day's list was ticked off.
    func isComplete(on date: Date, plan: RoutinePlan, calendar: Calendar = .current) -> Bool {
        fraction(on: date, plan: plan, calendar: calendar).map { $0 >= 1 } ?? false
    }

    /// Complete days in a row, ending today. A today that isn't finished yet doesn't break
    /// the run: it is counted from yesterday until the day is over. A day with nothing on
    /// its list neither adds to the run nor ends it.
    func streak(plan: RoutinePlan, today: Date = .now, calendar: Calendar = .current) -> Int {
        guard !plan.isEmpty else { return 0 }
        var day = calendar.startOfDay(for: today)
        var isToday = true
        var count = 0
        // Days in a row with nothing on their list. No rhythm leaves a month between two
        // turns, so that many of them means the days before the routine began.
        var idle = 0
        for _ in 0..<3650 {
            if let fraction = fraction(on: day, plan: plan, calendar: calendar) {
                idle = 0
                if fraction >= 1 {
                    count += 1
                } else if !isToday {
                    break
                }
            } else {
                idle += 1
                if idle > 31 { break }
            }
            isToday = false
            guard let before = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return count
    }

    /// How many of the last `count` days, today included, were complete.
    func completeDays(inLast count: Int, plan: RoutinePlan, today: Date = .now, calendar: Calendar = .current) -> Int {
        Self.lastDays(count, today: today, calendar: calendar)
            .filter { isComplete(on: $0, plan: plan, calendar: calendar) }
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
