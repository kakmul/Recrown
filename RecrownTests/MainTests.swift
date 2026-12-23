import XCTest
@testable import Recrown

/// What the tabs work out from the scans, the plan and the routine log.
@MainActor
final class MainTests: XCTestCase {
    private var calendar: Calendar!
    private var store: ScanStore!

    override func setUp() async throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        calendar = utc
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "MainTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws {
        store.clear()
        store = nil
    }

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    // MARK: - The next scan

    func testTheNextScanIsCountedInWholeDaysFromTheLastOne() {
        let schedule = ScanSchedule(cadence: .biweekly, lastScan: day(2026, 12, 1, hour: 21), calendar: calendar)

        XCTAssertEqual(schedule.due, day(2026, 12, 15, hour: 21))
        // Late one evening to early the next morning is still a day.
        XCTAssertEqual(schedule.daysUntilDue(from: day(2026, 12, 14, hour: 23)), 1)
        XCTAssertEqual(schedule.daysUntilDue(from: day(2026, 12, 15, hour: 1)), 0)
        XCTAssertTrue(schedule.isDue(day(2026, 12, 15, hour: 1)))
        XCTAssertEqual(schedule.daysUntilDue(from: day(2026, 12, 18)), -3)
        XCTAssertFalse(schedule.isDue(day(2026, 12, 2)))
    }

    func testTheWaitFillsUpAndStopsAtFull() {
        let schedule = ScanSchedule(cadence: .biweekly, lastScan: day(2026, 12, 1), calendar: calendar)

        XCTAssertEqual(schedule.elapsed(at: day(2026, 12, 1)), 0, accuracy: 0.001)
        XCTAssertEqual(schedule.elapsed(at: day(2026, 12, 8)), 0.5, accuracy: 0.001)
        XCTAssertEqual(schedule.elapsed(at: day(2027, 3, 1)), 1, accuracy: 0.001)
        XCTAssertEqual(schedule.elapsed(at: day(2026, 11, 1)), 0, accuracy: 0.001)
    }

    func testTheScansToComeFollowTheRhythm() {
        let schedule = ScanSchedule(cadence: .monthly, lastScan: day(2026, 12, 14), calendar: calendar)

        XCTAssertEqual(schedule.upcoming(3), [day(2027, 1, 14), day(2027, 2, 14), day(2027, 3, 14)])
        XCTAssertEqual(schedule.upcoming(0), [])
    }

    func testTheJourneyCountsFromTheBaseline() {
        let journey = Journey(start: day(2026, 10, 14), span: .sixMonths, calendar: calendar)

        XCTAssertEqual(journey.day(at: day(2026, 10, 14)), 1)
        XCTAssertEqual(journey.day(at: day(2026, 10, 15, hour: 1)), 2)
        XCTAssertEqual(journey.end, day(2027, 4, 14))
        XCTAssertEqual(journey.progress(at: day(2026, 10, 14)) ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(journey.progress(at: day(2028, 1, 1)) ?? -1, 1, accuracy: 0.001)

        // Open-ended tracking has a day count and no end to measure against.
        let open = Journey(start: day(2026, 10, 14), span: .openEnded, calendar: calendar)
        XCTAssertNil(open.end)
        XCTAssertNil(open.progress(at: day(2027, 1, 1)))
        XCTAssertEqual(open.day(at: day(2026, 10, 24)), 11)
    }

    func testDaysAreSaidInWords() {
        XCTAssertEqual(DayDistance.phrase(0), "Today")
        XCTAssertEqual(DayDistance.phrase(1), "Tomorrow")
        XCTAssertEqual(DayDistance.phrase(12), "In 12 days")
        XCTAssertEqual(DayDistance.phrase(-1), "Yesterday")
        XCTAssertEqual(DayDistance.phrase(-3), "3 days ago")
    }

    // MARK: - Who may scan

    func testTheBaselineIsOpenToEveryoneAndLaterScansComeWithPlus() {
        XCTAssertTrue(MainModel.mayScan(isPlus: false, scanCount: 0))
        XCTAssertFalse(MainModel.mayScan(isPlus: false, scanCount: 1))
        XCTAssertTrue(MainModel.mayScan(isPlus: true, scanCount: 1))
        XCTAssertTrue(MainModel.mayScan(isPlus: true, scanCount: 12))

        let main = MainModel(store: store)
        main.startScan(isPlus: false, cadence: .monthly)
        XCTAssertTrue(main.isScanning)
        XCTAssertFalse(main.showsPaywall)
    }

    func testAfterAScanTheNextOneWaitsUntilItIsDue() throws {
        let last = day(2026, 12, 14, hour: 21)

        // Nothing to wait for before the baseline.
        XCTAssertFalse(MainModel.mustWait(lastScan: nil, cadence: .monthly, now: day(2026, 12, 22), calendar: calendar))
        XCTAssertTrue(MainModel.mustWait(lastScan: last, cadence: .monthly, now: day(2026, 12, 14, hour: 22), calendar: calendar))
        XCTAssertTrue(MainModel.mustWait(lastScan: last, cadence: .monthly, now: day(2027, 1, 13, hour: 23), calendar: calendar))
        // The due day counts from its first minute, and so does every day after it.
        XCTAssertFalse(MainModel.mustWait(lastScan: last, cadence: .monthly, now: day(2027, 1, 14, hour: 0), calendar: calendar))
        XCTAssertFalse(MainModel.mustWait(lastScan: last, cadence: .monthly, now: day(2027, 2, 20), calendar: calendar))
        // A shorter rhythm opens the scanner sooner; none chosen counts as monthly.
        XCTAssertFalse(MainModel.mustWait(lastScan: last, cadence: .biweekly, now: day(2026, 12, 28), calendar: calendar))
        XCTAssertTrue(MainModel.mustWait(lastScan: last, cadence: nil, now: day(2026, 12, 28), calendar: calendar))

        let shots = Dictionary(uniqueKeysWithValues: ScanAngle.allCases.compactMap { angle in
            ShotProcessor.make(from: ScanSamples.jpeg(for: angle, strokes: 40)).map { (angle, $0) }
        })
        let scan = try store.save(shots, date: .now)
        let main = MainModel(store: store)

        // The scanner stays shut, with or without Plus, and no offer comes up either.
        main.startScan(isPlus: true, cadence: .monthly)
        main.startScan(isPlus: false, cadence: .monthly)
        XCTAssertFalse(main.isScanning)
        XCTAssertFalse(main.showsPaywall)

        // On the due day it opens.
        let due = ScanSchedule(cadence: .monthly, lastScan: scan.date).due
        main.startScan(isPlus: true, cadence: .monthly, now: due)
        XCTAssertTrue(main.isScanning)
    }

    func testScansAreNamedByTheirPlaceAndCanBeRemoved() throws {
        let shots = Dictionary(uniqueKeysWithValues: ScanAngle.allCases.compactMap { angle in
            ShotProcessor.make(from: ScanSamples.jpeg(for: angle, strokes: 40)).map { (angle, $0) }
        })
        let first = try store.save(shots, date: day(2026, 10, 14))
        let second = try store.save(shots, date: day(2026, 11, 14))
        let main = MainModel(store: store)

        XCTAssertEqual(main.scans.map(\.id), [first.id, second.id])
        XCTAssertEqual(main.title(of: first), "Baseline")
        XCTAssertEqual(main.title(of: second), "Scan 2")
        XCTAssertEqual(main.baseline?.id, first.id)
        XCTAssertEqual(main.latest?.id, second.id)

        // With a scan on the phone, someone who hasn't subscribed gets the offer.
        main.startScan(isPlus: false, cadence: .monthly)
        XCTAssertFalse(main.isScanning)
        XCTAssertTrue(main.showsPaywall)

        main.delete(second)
        XCTAssertEqual(main.scans.map(\.id), [first.id])
        XCTAssertNil(store.scan(second.id))
        XCTAssertNotNil(store.image(.front, in: first))
    }

    // MARK: - The routine

    func testOnlyDailyTreatmentsCountTowardADay() {
        var profile = UserProfile()
        profile.treatments = [.minoxidil, .supplements, .microneedling, .transplant]

        XCTAssertEqual(profile.dailyTreatments, [.minoxidil, .supplements])
        XCTAssertEqual(profile.occasionalTreatments, [.microneedling])
        XCTAssertEqual(profile.activeTreatments, [.minoxidil, .supplements, .microneedling, .transplant])

        profile.treatments = [.nothing]
        XCTAssertTrue(profile.activeTreatments.isEmpty)
    }

    func testADayIsCompleteWhenEverythingDailyIsTicked() {
        let daily: [Treatment] = [.minoxidil, .supplements]
        let today = day(2026, 12, 22)
        var log = RoutineLog()

        log.toggle(.minoxidil, on: today, calendar: calendar)
        XCTAssertEqual(log.fraction(on: today, plan: RoutinePlan(daily: daily), calendar: calendar) ?? -1, 0.5, accuracy: 0.001)
        XCTAssertFalse(log.isComplete(on: today, plan: RoutinePlan(daily: daily), calendar: calendar))

        // Something done now and then is kept, and doesn't count toward the day.
        log.toggle(.microneedling, on: today, calendar: calendar)
        XCTAssertEqual(log.fraction(on: today, plan: RoutinePlan(daily: daily), calendar: calendar) ?? -1, 0.5, accuracy: 0.001)

        log.toggle(.supplements, on: today, calendar: calendar)
        XCTAssertTrue(log.isComplete(on: today, plan: RoutinePlan(daily: daily), calendar: calendar))
        XCTAssertEqual(log.done(on: today, calendar: calendar), [.minoxidil, .supplements, .microneedling])

        // Tapping again takes it back, and a day with nothing left is forgotten.
        log.toggle(.supplements, on: today, calendar: calendar)
        log.toggle(.minoxidil, on: today, calendar: calendar)
        log.toggle(.microneedling, on: today, calendar: calendar)
        XCTAssertEqual(log, RoutineLog())

        // With nothing daily in the routine no day is ever complete.
        XCTAssertFalse(log.isComplete(on: today, plan: RoutinePlan(daily: []), calendar: calendar))
    }

    func testAStreakRunsUpToTodayAndAnOpenTodayDoesNotBreakIt() {
        let daily: [Treatment] = [.minoxidil]
        let today = day(2026, 12, 22)
        var log = RoutineLog()
        for offset in 1...3 {
            log.toggle(.minoxidil, on: day(2026, 12, 22 - offset), calendar: calendar)
        }

        // Yesterday and the two days before; today isn't over yet.
        XCTAssertEqual(log.streak(plan: RoutinePlan(daily: daily), today: today, calendar: calendar), 3)
        log.toggle(.minoxidil, on: today, calendar: calendar)
        XCTAssertEqual(log.streak(plan: RoutinePlan(daily: daily), today: today, calendar: calendar), 4)

        // A missed day ends the run that came before it.
        log.toggle(.minoxidil, on: day(2026, 12, 20), calendar: calendar)
        XCTAssertEqual(log.streak(plan: RoutinePlan(daily: daily), today: today, calendar: calendar), 2)
        XCTAssertEqual(log.completeDays(inLast: 7, plan: RoutinePlan(daily: daily), today: today, calendar: calendar), 3)
        XCTAssertEqual(log.streak(plan: RoutinePlan(daily: []), today: today, calendar: calendar), 0)
    }

    func testTheLogComesBackAsItWasSaved() throws {
        let suite = "MainTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let saved = RoutineStore(defaults: defaults)
        saved.toggle(.minoxidil, on: day(2026, 12, 22))
        XCTAssertEqual(RoutineStore(defaults: defaults).log, saved.log)
        XCTAssertFalse(saved.log.done(on: day(2026, 12, 22)).isEmpty)

        RoutineStore.clearSaved(in: defaults)
        XCTAssertEqual(RoutineStore(defaults: defaults).log, RoutineLog())
    }

    // MARK: - The heatmap

    func testTheLogKnowsItsFirstDay() {
        var log = RoutineLog()
        XCTAssertNil(log.firstDay(calendar: calendar))

        log.toggle(.minoxidil, on: day(2026, 12, 3, hour: 0), calendar: calendar)
        log.toggle(.supplements, on: day(2026, 11, 30, hour: 21), calendar: calendar)
        log.toggle(.minoxidil, on: day(2027, 1, 2, hour: 0), calendar: calendar)
        XCTAssertEqual(log.firstDay(calendar: calendar), day(2026, 11, 30, hour: 0))
    }

    func testTheHeatmapStartsWithTheWeekTheRecordBeganIn() {
        var sundays: Calendar = calendar
        sundays.firstWeekday = 1
        // A Monday, three weeks and a day before a Tuesday.
        let window = HeatmapWindow(start: day(2026, 11, 30, hour: 9), today: day(2026, 12, 22, hour: 15), calendar: sundays)

        XCTAssertEqual(window.firstDay, day(2026, 11, 29, hour: 0))
        XCTAssertEqual(window.date(column: 0, row: 1), day(2026, 11, 30, hour: 0))
        XCTAssertEqual(window.date(column: 3, row: 2), day(2026, 12, 22, hour: 0))
        XCTAssertNil(window.date(column: 26, row: 0))
        XCTAssertNil(window.date(column: 0, row: 7))

        XCTAssertEqual(window.place(of: day(2026, 11, 29, hour: 0)), .before)
        XCTAssertEqual(window.place(of: day(2026, 11, 30, hour: 0)), .tracked)
        XCTAssertEqual(window.place(of: day(2026, 12, 22, hour: 23)), .tracked)
        XCTAssertEqual(window.place(of: day(2026, 12, 23, hour: 0)), .future)

        // December begins in the first week shown, so no name is put before it.
        XCTAssertEqual(window.monthLabels().prefix(2).map(\.column), [0, 4])
        XCTAssertEqual(window.monthLabels().first?.month, day(2026, 12, 1, hour: 0))
    }

    func testALongRecordShowsItsNewestWeeks() {
        var sundays: Calendar = calendar
        sundays.firstWeekday = 1
        let window = HeatmapWindow(start: day(2026, 1, 1, hour: 0), today: day(2026, 12, 22, hour: 0), weeks: 26, calendar: sundays)

        XCTAssertEqual(window.firstDay, day(2026, 6, 28, hour: 0))
        XCTAssertEqual(window.date(column: 25, row: 2), day(2026, 12, 22, hour: 0))
        // The first week gets the name of the month it is in when none begins near it.
        XCTAssertEqual(window.monthLabels().first?.column, 0)
        XCTAssertEqual(window.monthLabels().count, 6)

        // A start that is still to come counts from today.
        let early = HeatmapWindow(start: day(2027, 3, 1, hour: 0), today: day(2026, 12, 22, hour: 0), calendar: sundays)
        XCTAssertEqual(early.start, day(2026, 12, 22, hour: 0))
        XCTAssertEqual(early.firstDay, day(2026, 12, 20, hour: 0))
    }

    // MARK: - The reminder

    func testTheReminderComesAtTenOnTheDueDay() {
        let last = day(2026, 12, 1, hour: 21)

        XCTAssertEqual(
            ScanReminders.fireDate(lastScan: last, cadence: .biweekly, now: day(2026, 12, 2), calendar: calendar),
            day(2026, 12, 15, hour: 10)
        )
        // Once that moment has passed it comes at the next ten o'clock.
        XCTAssertEqual(
            ScanReminders.fireDate(lastScan: last, cadence: .biweekly, now: day(2026, 12, 20, hour: 8), calendar: calendar),
            day(2026, 12, 20, hour: 10)
        )
        XCTAssertEqual(
            ScanReminders.fireDate(lastScan: last, cadence: .biweekly, now: day(2026, 12, 20, hour: 15), calendar: calendar),
            day(2026, 12, 21, hour: 10)
        )
    }
}
