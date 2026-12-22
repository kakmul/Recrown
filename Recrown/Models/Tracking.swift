import Foundation

/// When the next scan is due, worked out from the last one and the rhythm the person chose.
nonisolated struct ScanSchedule: Equatable, Sendable {
    let cadence: ScanCadence
    let lastScan: Date
    var calendar = Calendar.current

    var due: Date {
        cadence.nextScan(after: lastScan, calendar: calendar)
    }

    /// Whole days from today to the due day: 0 on the day itself, below zero once it has
    /// passed.
    func daysUntilDue(from now: Date = .now) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: due)
        ).day ?? 0
    }

    func isDue(_ now: Date = .now) -> Bool {
        daysUntilDue(from: now) <= 0
    }

    /// How much of the wait between the last scan and the next has gone by, 0 to 1.
    func elapsed(at now: Date = .now) -> Double {
        let whole = due.timeIntervalSince(lastScan)
        guard whole > 0 else { return 1 }
        return min(max(now.timeIntervalSince(lastScan) / whole, 0), 1)
    }

    /// The next scans on this rhythm, the one that is due first.
    func upcoming(_ count: Int) -> [Date] {
        var dates: [Date] = []
        var date = lastScan
        for _ in 0..<max(count, 0) {
            date = cadence.nextScan(after: date, calendar: calendar)
            dates.append(date)
        }
        return dates
    }
}

nonisolated extension TrackingSpan {
    /// The day tracking that began on `start` runs to. Nil when it is open-ended.
    func end(from start: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .threeMonths: calendar.date(byAdding: .month, value: 3, to: start)
        case .sixMonths: calendar.date(byAdding: .month, value: 6, to: start)
        case .year: calendar.date(byAdding: .year, value: 1, to: start)
        case .openEnded: nil
        }
    }
}

/// How far along the person is in the stretch of time they set out to track.
nonisolated struct Journey: Equatable, Sendable {
    /// The day of the baseline scan.
    let start: Date
    let span: TrackingSpan?
    var calendar = Calendar.current

    /// The day of the journey, counting the baseline's day as day 1.
    func day(at now: Date = .now) -> Int {
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: start),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        return max(days, 0) + 1
    }

    var end: Date? {
        span?.end(from: start, calendar: calendar)
    }

    /// The share of the span that has gone by, 0 to 1. Nil when it is open-ended.
    func progress(at now: Date = .now) -> Double? {
        guard let end else { return nil }
        let whole = end.timeIntervalSince(start)
        guard whole > 0 else { return 1 }
        return min(max(now.timeIntervalSince(start) / whole, 0), 1)
    }
}

/// A day counted from today, in words: "Today", "Tomorrow", "In 12 days", "3 days ago".
nonisolated enum DayDistance {
    static func phrase(_ days: Int) -> String {
        switch days {
        case 0: "Today"
        case 1: "Tomorrow"
        case -1: "Yesterday"
        case 2...: "In \(days) days"
        default: "\(-days) days ago"
        }
    }
}
