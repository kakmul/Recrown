import XCTest
@testable import Recrown

/// Where the baseline scan sits in the onboarding, and what taking it sets off.
@MainActor
final class OnboardingTests: XCTestCase {
    private var store: ScanStore!

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "OnboardingTests-\(UUID().uuidString)"))
    }

    override func tearDown() async throws {
        store.clear()
        store = nil
    }

    func testTheScanComesRightAfterTheName() {
        let model = OnboardingModel(scans: store)

        XCTAssertEqual(model.step(after: .welcome), .name)
        XCTAssertEqual(model.step(after: .name), .scan)
        XCTAssertEqual(model.step(after: .scan), .gender)
        XCTAssertEqual(model.step(before: .gender), .scan)
        XCTAssertTrue(OnboardingStep.scan.isImmersive)
        XCTAssertEqual(OnboardingStep.scan.primaryTitle, "Start scan")
        XCTAssertEqual(OnboardingStep.scan.secondaryTitle, "Not now")
    }

    func testTheScanStepStaysOnceThereIsAScan() throws {
        let scan = try store.save(try Self.shots())
        let model = OnboardingModel(scans: store)

        XCTAssertEqual(model.scan?.id, scan.id)
        XCTAssertEqual(model.step(after: .name), .scan)
        XCTAssertEqual(model.step(before: .gender), .scan)
    }

    func testANewScanTakesThePlaceOfTheOneFromAnEarlierTry() throws {
        _ = try store.save(try Self.shots(), date: .now.addingTimeInterval(-3600))
        let model = OnboardingModel(step: .scan, scans: store)

        let new = try store.save(try Self.shots())
        model.scanFinished(new)

        XCTAssertEqual(store.all().map(\.id), [new.id])
        XCTAssertEqual(store.baseline?.id, new.id)
        XCTAssertEqual(model.scan?.id, new.id)
    }

    func testScansOfSomeoneWhoUsesTheAppAreLeftAlone() throws {
        for day in 1...2 {
            _ = try store.save(try Self.shots(), date: .now.addingTimeInterval(Double(-day) * 86_400))
        }
        let model = OnboardingModel(step: .scan, scans: store)

        model.scanFinished(try store.save(try Self.shots()))

        XCTAssertEqual(store.all().count, 3)
    }

    func testTheQuestionsCarryOnAfterAFinishedScan() throws {
        let model = OnboardingModel(step: .scan, scans: store)

        model.primaryTapped()
        XCTAssertTrue(model.isScanning)

        let scan = try store.save(try Self.shots())
        model.scanFinished(scan)

        XCTAssertFalse(model.isScanning)
        XCTAssertEqual(model.step, .gender)
        XCTAssertEqual(model.scan?.id, scan.id)
    }

    func testTheQuestionsRunFromTheScanToThePageThatShowsIt() {
        let model = OnboardingModel(scans: store)

        var steps: [OnboardingStep] = []
        var step = OnboardingStep.scan
        while let next = model.step(after: step), next != .scanExplainer {
            steps.append(next)
            step = next
        }

        XCTAssertEqual(steps, [
            .gender, .age, .hairType, .hairLength, .concerns, .zones, .duration, .insight,
            .familyHistory, .stress, .treatments, .washRhythm, .styling, .scalpFeel, .shedding, .perspective,
            .checkHabit, .mindshare, .goal, .trackingSpan,
        ])
        // Eighteen questions and two pauses.
        XCTAssertEqual(steps.filter { $0 != .insight && $0 != .perspective }.count, 18)
        XCTAssertEqual(model.step(after: .trackingSpan), .scanExplainer)
        XCTAssertEqual(OnboardingStep.welcome.footnote, "Takes about 4 minutes")
    }

    func testEachNewQuestionWaitsForItsAnswer() {
        let questions: [OnboardingStep] = [
            .hairType, .hairLength, .stress, .washRhythm, .styling, .scalpFeel, .shedding,
            .checkHabit, .mindshare, .trackingSpan,
        ]
        for step in questions {
            let unanswered = OnboardingModel(step: step, scans: store)
            XCTAssertFalse(unanswered.canContinue, "\(step)")
            let answered = OnboardingModel(step: step, profile: .sample, scans: store)
            XCTAssertTrue(answered.canContinue, "\(step)")
        }
        // The pause has nothing to answer.
        XCTAssertTrue(OnboardingModel(step: .perspective, scans: store).canContinue)
    }

    func testAnAnswerThatRulesOutTheOthersStandsAlone() {
        let model = OnboardingModel(scans: store)

        model.toggle(StylingHabit.heat)
        model.toggle(StylingHabit.coloring)
        XCTAssertEqual(model.profile.styling, [.heat, .coloring])
        model.toggle(StylingHabit.noneOfThese)
        XCTAssertEqual(model.profile.styling, [.noneOfThese])
        model.toggle(StylingHabit.headwear)
        XCTAssertEqual(model.profile.styling, [.headwear])
        model.toggle(StylingHabit.headwear)
        XCTAssertTrue(model.profile.styling.isEmpty)

        model.toggle(ScalpFeel.itchy)
        model.toggle(ScalpFeel.flaky)
        XCTAssertEqual(model.profile.scalpFeel, [.itchy, .flaky])
        model.toggle(ScalpFeel.comfortable)
        XCTAssertEqual(model.profile.scalpFeel, [.comfortable])
        model.toggle(ScalpFeel.oily)
        XCTAssertEqual(model.profile.scalpFeel, [.oily])
    }

    func testAProfileSavedBeforeTheNewQuestionsStillOpens() throws {
        // What the app saved before it asked about the hair and the routine.
        let saved = Data("""
        {"name":"Alex","gender":"woman","age":"from25to34","concerns":["shedding"],"zones":["crown"],
         "zonesUnsure":false,"duration":"sixToTwelveMonths","familyHistory":"mothersSide",
         "treatments":["minoxidil"],"goal":"regrow","cadence":"quarterly","remindersEnabled":true,
         "createdAt":788918400}
        """.utf8)

        let profile = try JSONDecoder().decode(UserProfile.self, from: saved)

        XCTAssertEqual(profile.name, "Alex")
        XCTAssertEqual(profile.gender, .woman)
        XCTAssertEqual(profile.concerns, [.shedding])
        XCTAssertEqual(profile.zones, [.crown])
        XCTAssertEqual(profile.treatments, [.minoxidil])
        XCTAssertEqual(profile.cadence, .quarterly)
        XCTAssertTrue(profile.remindersEnabled)
        XCTAssertEqual(profile.createdAt, Date(timeIntervalSinceReferenceDate: 788_918_400))
        XCTAssertNil(profile.hairType)
        XCTAssertNil(profile.trackingSpan)
        XCTAssertTrue(profile.styling.isEmpty)
        XCTAssertTrue(profile.scalpFeel.isEmpty)
        XCTAssertNil(profile.hairSummary)

        // What is saved now comes back whole.
        var full = UserProfile.sample
        full.createdAt = Date(timeIntervalSinceReferenceDate: 788_918_400)
        XCTAssertEqual(try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(full)), full)
        XCTAssertEqual(full.hairSummary, "Medium, wavy")
    }

    func testSomeoneWhoHasNotSubscribedRestsOnTheSummaryOfTheirScan() {
        // At launch and whenever the offer is closed.
        XCTAssertEqual(Landing.current(isPlus: false, hasCheckedPlus: true, hasScan: true), .summary)
        // A subscriber goes into the app, as soon as that is known.
        XCTAssertEqual(Landing.current(isPlus: true, hasCheckedPlus: true, hasScan: true), .home)
        XCTAssertEqual(Landing.current(isPlus: true, hasCheckedPlus: false, hasScan: true), .home)
        // Until the App Store has been asked, nobody is taken for someone who hasn't.
        XCTAssertEqual(Landing.current(isPlus: false, hasCheckedPlus: false, hasScan: true), .waiting)
        // With no scan there is no summary: Home has the scan to take.
        XCTAssertEqual(Landing.current(isPlus: false, hasCheckedPlus: true, hasScan: false), .home)
    }

    func testTheRatingPageComesOnceBeforeTheOffer() {
        XCTAssertEqual(FollowUp.afterSummary(isPlus: false, hasSeenRating: false), .rating)
        XCTAssertEqual(FollowUp.afterSummary(isPlus: false, hasSeenRating: true), .offer)
        // A subscriber is asked for nothing on the way in.
        XCTAssertNil(FollowUp.afterSummary(isPlus: true, hasSeenRating: false))
        XCTAssertNil(FollowUp.afterSummary(isPlus: true, hasSeenRating: true))
    }

    func testNoStandInReviewIsKeptAmongTheRealOnes() {
        for review in Testimonial.all {
            XCTAssertFalse(review.isSample, review.name)
            XCTAssertFalse(review.name.trimmingCharacters(in: .whitespaces).isEmpty)
            XCTAssertFalse(review.text.trimmingCharacters(in: .whitespaces).isEmpty)
            XCTAssertTrue((1...5).contains(review.stars), review.name)
        }
        // The stand-ins say what they are, and show only while there is no real review.
        XCTAssertTrue(Testimonial.samples.allSatisfy(\.isSample))
        // Nobody wrote a stand-in, so none has a face put to it.
        XCTAssertTrue(Testimonial.samples.allSatisfy { $0.photo == nil })
        XCTAssertEqual(Set(Testimonial.samples.map(\.id)).count, Testimonial.samples.count)
        XCTAssertEqual(Testimonial.shown, Testimonial.all.isEmpty ? Testimonial.samples : Testimonial.all)
        XCTAssertEqual(Testimonial(name: " alex", stars: 5, text: "x").initial, "A")
    }

    func testClosingTheScannerStaysOnTheScanStep() {
        let model = OnboardingModel(step: .scan, scans: store)

        model.primaryTapped()
        model.scanCanceled()

        XCTAssertFalse(model.isScanning)
        XCTAssertEqual(model.step, .scan)
        XCTAssertNil(model.scan)
        XCTAssertEqual(model.step(after: .scan), .gender, "“Not now” goes on without a scan.")
    }

    private static func shots() throws -> [ScanAngle: Shot] {
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = try XCTUnwrap(ShotProcessor.make(from: ScanSamples.jpeg(for: angle)))
        }
        return shots
    }
}
