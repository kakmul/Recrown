import XCTest
@testable import Recrown

/// What the care guide lists, and for whom.
@MainActor
final class CareGuideTests: XCTestCase {
    private func profile(_ change: (inout UserProfile) -> Void) -> UserProfile {
        var profile = UserProfile()
        change(&profile)
        return profile
    }

    private func suggested(_ profile: UserProfile) -> [Treatment] {
        CareGuide.suggestions(for: profile).map(\.treatment)
    }

    // MARK: - Where to start

    func testThePrescriptionTabletsAreListedOnlyForTheGroupTheyAreUsedIn() {
        let man = suggested(profile { $0.gender = .man; $0.concerns = [.crownThinning] })
        XCTAssertTrue(man.contains(.finasteride))
        XCTAssertFalse(man.contains(.spironolactone))

        let woman = suggested(profile { $0.gender = .woman; $0.concerns = [.wideningPart] })
        XCTAssertFalse(woman.contains(.finasteride))
        XCTAssertTrue(woman.contains(.spironolactone))

        for gender in [Gender.nonBinary, .undisclosed, nil] {
            let other = suggested(profile { $0.gender = gender; $0.concerns = [.overallThinning] })
            XCTAssertEqual(other.first, .minoxidil)
            XCTAssertFalse(other.contains(.finasteride))
            XCTAssertFalse(other.contains(.spironolactone))
        }
    }

    func testNothingForPatternHairLossIsListedForSomeoneWhoHasNoticedNoThinning() {
        XCTAssertEqual(suggested(profile { $0.gender = .man; $0.concerns = [.monitoring] }), [])
        XCTAssertEqual(suggested(profile { $0.gender = .man }), [])
        // Shedding by itself is not pattern hair loss either.
        XCTAssertEqual(suggested(profile { $0.gender = .woman; $0.concerns = [.shedding] }), [])
    }

    func testAnAntiDandruffShampooIsListedForAFlakyOrItchyScalp() {
        XCTAssertEqual(suggested(profile { $0.scalpFeel = [.flaky] }), [.medicatedShampoo])
        XCTAssertEqual(suggested(profile { $0.scalpFeel = [.itchy] }), [.medicatedShampoo])
        XCTAssertEqual(suggested(profile { $0.scalpFeel = [.oily, .comfortable] }), [])
    }

    func testWhatIsAlreadyInTheRoutineIsNotListedAgain() {
        let listed = suggested(profile {
            $0.gender = .man
            $0.concerns = [.recedingHairline]
            $0.scalpFeel = [.flaky]
            $0.treatments = [.minoxidil, .medicatedShampoo]
        })
        XCTAssertEqual(listed, [.finasteride])
    }

    func testEverySuggestionHasANoteToOpen() {
        for gender in Gender.allCases {
            let everything = profile {
                $0.gender = gender
                $0.concerns = Set(Concern.allCases)
                $0.scalpFeel = Set(ScalpFeel.allCases)
            }
            for suggestion in CareGuide.suggestions(for: everything) {
                XCTAssertNotNil(CareGuide.note(for: suggestion.treatment, gender: gender))
            }
        }
    }

    func testEveryTreatmentButNothingYetHasANote() {
        for treatment in Treatment.allCases {
            let note = CareGuide.note(for: treatment, gender: nil)
            // The care items are explained on the washing and care page instead.
            XCTAssertEqual(note == nil, treatment == .nothing || treatment.isCare, "\(treatment)")
            if let note {
                XCTAssertFalse(note.usage.isEmpty, "\(treatment)")
                XCTAssertFalse(note.cautions.isEmpty, "\(treatment)")
            }
        }
    }

    func testMinoxidilFollowsTheMensOrTheWomensLabel() throws {
        let men = try XCTUnwrap(CareGuide.note(for: .minoxidil, gender: .man))
        XCTAssertTrue(men.usage[0].contains("twice a day"))
        XCTAssertTrue(men.cautions.contains { $0.contains("no regrowth after 4 months.") })
        XCTAssertFalse(men.cautions.contains { $0.contains("pregnant") })
        XCTAssertEqual(men.sources.first, .mensMinoxidilLabel)

        let women = try XCTUnwrap(CareGuide.note(for: .minoxidil, gender: .woman))
        XCTAssertTrue(women.usage[0].contains("once a day"))
        XCTAssertTrue(women.cautions.contains { $0.contains("no regrowth after 6 months.") })
        XCTAssertTrue(women.cautions.contains { $0.contains("pregnant or breastfeeding") })
        XCTAssertEqual(women.sources.first, .womensMinoxidilLabel)

        // Where the answer doesn't say which label applies, both are given.
        let either = try XCTUnwrap(CareGuide.note(for: .minoxidil, gender: .undisclosed))
        XCTAssertTrue(either.usage[0].contains("twice a day") && either.usage[0].contains("once a day"))
        XCTAssertTrue(either.cautions.contains { $0.contains("pregnant or breastfeeding") })
        XCTAssertEqual(either.sources.count, 3)
    }

    func testAManWithOnlyARecedingHairlineIsToldTheLabelDoesNotCoverIt() {
        let hairline = CareGuide.suggestions(for: profile { $0.gender = .man; $0.concerns = [.recedingHairline] })
        XCTAssertTrue(hairline[0].reason.contains("not the hairline"))
        let crown = CareGuide.suggestions(for: profile { $0.gender = .man; $0.concerns = [.recedingHairline, .crownThinning] })
        XCTAssertFalse(crown[0].reason.contains("not the hairline"))
    }

    // MARK: - A dermatologist first

    func testPatchyLossASoreScalpAndRecentSheddingSendToADermatologistFirst() {
        XCTAssertNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.crownThinning]; $0.scalpFeel = [.itchy] }))
        XCTAssertNotNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.patches] }))
        XCTAssertNotNil(CareGuide.doctorFirst(for: profile { $0.scalpFeel = [.tender] }))
        XCTAssertNotNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.shedding]; $0.duration = .underSixMonths }))
        // Shedding that has gone on for years is not sudden.
        XCTAssertNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.shedding]; $0.duration = .overThreeYears }))
        // The label says minoxidil isn't for hair loss that doesn't run in the family.
        XCTAssertNotNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.crownThinning]; $0.familyHistory = .noHistory }))
        XCTAssertNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.crownThinning]; $0.familyHistory = .fathersSide }))
        XCTAssertNil(CareGuide.doctorFirst(for: profile { $0.concerns = [.monitoring]; $0.familyHistory = .noHistory }))
    }

    // MARK: - Washing

    func testWashingGoesByTheHairTypeAndHowOilyTheScalpGets() {
        // Curly and coily hair is washed less often, an oily scalp or not.
        let coily = CareGuide.washing(for: profile { $0.scalpFeel = [.oily]; $0.hairType = .coily })
        XCTAssertEqual(coily.rhythm, "When it needs it, at least every 2 to 3 weeks")
        XCTAssertTrue(coily.sources.contains(.aadBlackHair))
        let curly = CareGuide.washing(for: profile { $0.hairType = .curly })
        XCTAssertEqual(curly.rhythm, coily.rhythm)
        XCTAssertFalse(curly.sources.contains(.aadBlackHair))

        let oily = CareGuide.washing(for: profile { $0.scalpFeel = [.oily]; $0.hairType = .straight })
        XCTAssertEqual(oily.rhythm, "Every day, if it gets oily that fast")
        let straight = CareGuide.washing(for: profile { $0.hairType = .straight })
        XCTAssertEqual(straight.rhythm, "As often as it gets oily")
        XCTAssertEqual(CareGuide.washing(for: UserProfile()).rhythm, "As often as it gets oily")
    }

    func testSheddingMoreBringsTheNoteOnTemporaryShedding() {
        let calm = CareGuide.washing(for: profile { $0.shedding = .aFew })
        XCTAssertFalse(calm.sources.contains(.aadShedding))
        let more = CareGuide.washing(for: profile { $0.shedding = .moreThanBefore })
        XCTAssertEqual(more.care.count, calm.care.count + 1)
        XCTAssertTrue(more.sources.contains(.aadShedding))
    }

    func testWashingNamesOnlyTheTreatmentsThatAreInTheRoutine() {
        XCTAssertEqual(CareGuide.washing(for: profile { $0.treatments = [.finasteride, .supplements] }).withRoutine, [])
        let timed = CareGuide.washing(for: profile { $0.treatments = [.minoxidil, .transplant] }).withRoutine
        XCTAssertEqual(timed.count, 2)
        XCTAssertTrue(timed[0].hasPrefix("Minoxidil"))
        XCTAssertTrue(timed[1].hasPrefix("Hair transplant"))
    }

    func testCareNotesFollowTheStylingAnswers() {
        let plain = CareGuide.washing(for: profile { $0.styling = [.noneOfThese] }).care
        let styled = CareGuide.washing(for: profile { $0.styling = [.tightStyles, .heat, .coloring] }).care
        XCTAssertEqual(styled.count, plain.count + 3)
        XCTAssertFalse(CareGuide.washing(for: profile { $0.styling = [.noneOfThese] }).sources.contains(.aadTips))
        XCTAssertTrue(CareGuide.washing(for: profile { $0.styling = [.heat] }).sources.contains(.aadTips))
    }

    // MARK: - Care in the routine

    private var calendar: Calendar {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc
    }

    private func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 12))!
    }

    func testTheAnswersOnStylingDecideWhichCareItemsGoIntoTheRoutine() {
        XCTAssertEqual(CareGuide.carePlan(for: UserProfile()), [.wash])
        XCTAssertEqual(CareGuide.carePlan(for: profile { $0.styling = [.tightStyles, .heat, .coloring] }), [.wash, .looseStyle, .noHeat])
    }

    func testTheCareItemsAreAddedOnceAndThenLeftToThePerson() {
        var someone = profile { $0.treatments = [.nothing]; $0.styling = [.heat] }
        XCTAssertTrue(someone.addCareOnce())
        XCTAssertEqual(someone.treatments, [.nothing, .wash, .noHeat])
        // Taken out again, it stays out.
        someone.treatments.remove(.noHeat)
        XCTAssertFalse(someone.addCareOnce())
        XCTAssertEqual(someone.treatments, [.nothing, .wash])
    }

    func testAProfileSavedBeforeTheCareItemsGetsThemOnceWhenItIsRead() throws {
        let name = "CareGuideTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        ProfileStore.save(profile { $0.treatments = [.minoxidil] }, to: defaults)

        XCTAssertEqual(ProfileStore.loadAddingCare(from: defaults)?.treatments, [.minoxidil, .wash])
        var saved = try XCTUnwrap(ProfileStore.load(from: defaults))
        XCTAssertTrue(saved.careAdded)
        saved.treatments = [.minoxidil]
        ProfileStore.save(saved, to: defaults)
        XCTAssertEqual(ProfileStore.loadAddingCare(from: defaults)?.treatments, [.minoxidil])
    }

    func testTheOnboardingDoesNotAskAboutTheCareItems() {
        XCTAssertFalse(Treatment.asked.contains { $0.isCare })
        XCTAssertEqual(Treatment.asked.count + 3, Treatment.allCases.count)
    }

    func testWashingCountsTowardADayOnlyForSomeoneWhoWashesEveryDay() {
        let everyDay = profile { $0.treatments = [.minoxidil, .wash, .noHeat]; $0.washRhythm = .daily }
        XCTAssertEqual(everyDay.dailyTreatments, [.minoxidil, .wash, .noHeat])
        XCTAssertEqual(everyDay.occasionalTreatments, [])

        let weekly = profile { $0.treatments = [.minoxidil, .wash, .noHeat]; $0.washRhythm = .weekly }
        XCTAssertEqual(weekly.dailyTreatments, [.minoxidil, .noHeat])
        XCTAssertEqual(weekly.occasionalTreatments, [.wash])
    }

    func testTheWashRhythmIsThePersonsOwnAndDailyForStraightHairOnAnOilyScalp() {
        XCTAssertEqual(WashPlan(profile: profile { $0.washRhythm = .daily }).interval, 1)
        XCTAssertEqual(WashPlan(profile: profile { $0.washRhythm = .everyFewDays }).interval, 3)
        XCTAssertEqual(WashPlan(profile: profile { $0.washRhythm = .weekly }).interval, 7)
        XCTAssertEqual(WashPlan(profile: profile { $0.washRhythm = .lessOften }).interval, 14)
        XCTAssertEqual(WashPlan(profile: UserProfile()).interval, 3)
        let oily = profile { $0.washRhythm = .weekly; $0.hairType = .straight; $0.scalpFeel = [.oily] }
        XCTAssertEqual(WashPlan(profile: oily).interval, 1)
        // An oily scalp under coily hair keeps the person's own rhythm.
        let coily = profile { $0.washRhythm = .weekly; $0.hairType = .coily; $0.scalpFeel = [.oily] }
        XCTAssertEqual(WashPlan(profile: coily).interval, 7)
    }

    func testAWashIsDueOnceTheRhythmsDaysHavePassedSinceTheLastOne() {
        let weekly = WashPlan(profile: profile { $0.washRhythm = .weekly; $0.createdAt = self.day(10) })
        var log = RoutineLog()
        // Nothing logged yet: the turns are counted from the day the plan was made, and
        // there are none before it.
        XCTAssertTrue(weekly.isDue(on: day(10), log: log, calendar: calendar))
        XCTAssertFalse(weekly.isDue(on: day(9), log: log, calendar: calendar))
        XCTAssertFalse(weekly.isDue(on: day(11), log: log, calendar: calendar))
        XCTAssertTrue(weekly.isDue(on: day(17), log: log, calendar: calendar))
        XCTAssertEqual(weekly.detail(on: day(10), log: log, calendar: calendar), "About once a week · due")

        log.toggle(.wash, on: day(10), calendar: calendar)
        XCTAssertEqual(weekly.detail(on: day(10), log: log, calendar: calendar), "About once a week")
        XCTAssertFalse(weekly.isDue(on: day(11), log: log, calendar: calendar))
        XCTAssertEqual(weekly.detail(on: day(11), log: log, calendar: calendar), "About once a week · next in 6 days")
        XCTAssertFalse(weekly.isDue(on: day(16), log: log, calendar: calendar))
        XCTAssertEqual(weekly.detail(on: day(16), log: log, calendar: calendar), "About once a week · next in 1 day")
        XCTAssertTrue(weekly.isDue(on: day(17), log: log, calendar: calendar))

        // A turn that was missed isn't carried over: the next comes a week after it.
        XCTAssertFalse(weekly.isDue(on: day(18), log: log, calendar: calendar))
        XCTAssertTrue(weekly.isDue(on: day(24), log: log, calendar: calendar))

        let everyDay = WashPlan(profile: profile { $0.washRhythm = .daily })
        XCTAssertTrue(everyDay.isDue(on: day(11), log: log, calendar: calendar))
        XCTAssertEqual(everyDay.detail(on: day(11), log: log, calendar: calendar), "Every day")
    }

    func testADaysListHasWashingOnlyOnTheDaysItIsDue() {
        let plan = RoutinePlan(profile: profile {
            $0.treatments = [.minoxidil, .wash]
            $0.washRhythm = .everyFewDays
            $0.createdAt = self.day(10)
        })
        var log = RoutineLog()
        // With nothing ticked off, the days before the plan was made have no wash, and
        // after it every third day has one.
        XCTAssertEqual((7...16).filter { plan.items(on: day($0), log: log, calendar: calendar).contains(.wash) }, [10, 13, 16])
        log.toggle(.wash, on: day(10), calendar: calendar)
        XCTAssertEqual(plan.items(on: day(10), log: log, calendar: calendar), [.minoxidil, .wash])
        XCTAssertEqual(plan.items(on: day(11), log: log, calendar: calendar), [.minoxidil])
        XCTAssertEqual(plan.items(on: day(12), log: log, calendar: calendar), [.minoxidil])
        XCTAssertEqual(plan.items(on: day(13), log: log, calendar: calendar), [.minoxidil, .wash])
        // Washed a day early: that day shows it, and the count starts again from there.
        log.toggle(.wash, on: day(12), calendar: calendar)
        XCTAssertEqual(plan.items(on: day(12), log: log, calendar: calendar), [.minoxidil, .wash])
        XCTAssertEqual(plan.items(on: day(13), log: log, calendar: calendar), [.minoxidil])
        XCTAssertEqual(plan.items(on: day(15), log: log, calendar: calendar), [.minoxidil, .wash])

        // For someone who washes every day it is one of the everyday items.
        let everyDay = RoutinePlan(profile: profile { $0.treatments = [.minoxidil, .wash]; $0.washRhythm = .daily; $0.createdAt = self.day(10) })
        XCTAssertNil(everyDay.wash)
        XCTAssertEqual(everyDay.items(on: day(11), log: log, calendar: calendar), [.minoxidil, .wash])
    }

    func testADayIsCompleteWhenItsOwnListIsTickedOff() {
        let plan = RoutinePlan(profile: profile {
            $0.treatments = [.minoxidil, .wash]
            $0.washRhythm = .everyFewDays
            $0.createdAt = self.day(10)
        })
        var log = RoutineLog()
        for date in 10...13 {
            log.toggle(.minoxidil, on: day(date), calendar: calendar)
        }
        log.toggle(.wash, on: day(10), calendar: calendar)
        // The 13th is a wash day that wasn't washed on: half done, and the run ends before it.
        XCTAssertTrue(log.isComplete(on: day(12), plan: plan, calendar: calendar))
        XCTAssertEqual(log.fraction(on: day(13), plan: plan, calendar: calendar), 0.5)
        XCTAssertEqual(log.streak(plan: plan, today: day(14), calendar: calendar), 0)
        log.toggle(.wash, on: day(13), calendar: calendar)
        XCTAssertEqual(log.streak(plan: plan, today: day(14), calendar: calendar), 4)
    }

    func testADayWithNothingOnItsListNeitherAddsToTheStreakNorEndsIt() {
        // Washing is all there is, every 2 to 3 days.
        let plan = RoutinePlan(profile: profile { $0.treatments = [.wash]; $0.washRhythm = .everyFewDays; $0.createdAt = self.day(10) })
        XCTAssertFalse(plan.isEmpty)
        var log = RoutineLog()
        log.toggle(.wash, on: day(10), calendar: calendar)
        log.toggle(.wash, on: day(13), calendar: calendar)
        XCTAssertNil(log.fraction(on: day(11), plan: plan, calendar: calendar))
        XCTAssertEqual(log.streak(plan: plan, today: day(14), calendar: calendar), 2)
        // The 16th is a wash day that passed without one.
        XCTAssertEqual(log.streak(plan: plan, today: day(17), calendar: calendar), 0)
        XCTAssertTrue(RoutinePlan(profile: profile { $0.treatments = [.microneedling] }).isEmpty)
    }

    func testNothingYetRulesOutTheTreatmentsButNotTheCareItems() {
        let cleared = TreatmentsEditor.toggling(.nothing, in: [.minoxidil, .supplements, .wash, .noHeat])
        XCTAssertEqual(cleared, [.nothing, .wash, .noHeat])
        XCTAssertEqual(TreatmentsEditor.toggling(.looseStyle, in: cleared), [.nothing, .wash, .noHeat, .looseStyle])
        XCTAssertEqual(TreatmentsEditor.toggling(.minoxidil, in: cleared), [.minoxidil, .wash, .noHeat])
        XCTAssertEqual(TreatmentsEditor.toggling(.wash, in: cleared), [.nothing, .noHeat])
    }
}
