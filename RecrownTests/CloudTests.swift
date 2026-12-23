import Supabase
import UIKit
import XCTest
@testable import Recrown

/// The copy in the cloud, against a pretend database and a pretend picture service.
/// Nothing here reaches the network.
@MainActor
final class CloudTests: XCTestCase {
    private var store: ScanStore!
    private var defaults: UserDefaults!
    private var suite: String!
    private var backend: FakeBackend!
    private var photos: FakePhotos!

    private static let mia = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!
    private static let zoe = UUID(uuidString: "22222222-2222-4222-8222-222222222222")!
    /// 2027-01-15, 08:00 UTC.
    private static let agreed = Date(timeIntervalSince1970: 1_800_000_000)
    private nonisolated static let facts = DeviceFacts(
        model: "iPhone17,2", osVersion: "26.4", appVersion: "1.0", appBuild: "2", timeZone: "Asia/Jakarta", isDebug: true
    )
    /// Made once: every scan here is of the same five drawn pictures.
    private static let shots: [ScanAngle: Shot] = {
        var shots: [ScanAngle: Shot] = [:]
        for angle in ScanAngle.allCases {
            shots[angle] = ShotProcessor.make(from: ScanSamples.jpeg(for: angle, strokes: 40))
        }
        return shots
    }()

    override func setUp() async throws {
        store = ScanStore(root: FileManager.default.temporaryDirectory.appending(path: "CloudTests-\(UUID().uuidString)"))
        suite = "CloudTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        backend = FakeBackend(people: [Self.mia, Self.zoe])
        photos = FakePhotos()
    }

    override func tearDown() async throws {
        store.clear()
        defaults.removePersistentDomain(forName: suite)
    }

    // MARK: - Agreeing

    func testNothingLeavesThePhoneBeforeThePersonAgrees() async throws {
        ProfileStore.save(.sample, to: defaults)
        RoutineStore(defaults: defaults).toggle(.minoxidil, on: Self.agreed)
        _ = try saveScan()
        let sync = makeSync()

        XCTAssertTrue(sync.isAvailable)
        XCTAssertFalse(sync.keepsCopy)
        XCTAssertTrue(sync.asksToAgree(scanningInto: store))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.calls, [])
        XCTAssertNil(backend.signedIn, "Not even a sign-in is made.")
        XCTAssertEqual(photos.calls, [])
    }

    func testOnceAgreedEverythingThePhoneHoldsIsSent() async throws {
        ProfileStore.save(.sample, to: defaults)
        defaults.set(true, forKey: AppFlags.onboardedKey)
        RoutineStore(defaults: defaults).toggle(.minoxidil, on: Self.agreed)
        let scan = try saveScan()
        let sync = makeSync()

        sync.agree()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertTrue(sync.keepsCopy)
        XCTAssertFalse(sync.asksToAgree(scanningInto: store))
        XCTAssertEqual(backend.signedIn, Self.mia)
        let mia = CloudRows.id(Self.mia), id = CloudRows.id(scan.id)

        let device = try XCTUnwrap(backend.rows(.devices).first)
        XCTAssertEqual(device["user_id"], .text(mia))
        XCTAssertEqual(device["onboarded"], .flag(true))
        XCTAssertEqual(device["seen_rating"], .flag(false))
        XCTAssertEqual(device["storage_agreed_at"], .text("2027-01-15T08:00:00.000000Z"))
        XCTAssertEqual(device["model"], .text("iPhone17,2"))
        XCTAssertEqual(device["debug_build"], .flag(true))

        let profile = try XCTUnwrap(backend.rows(.profiles).first)
        XCTAssertEqual(profile["name"], .text("Alex"))
        XCTAssertEqual(profile["treatments"], .list(["minoxidil", "supplements"]))

        XCTAssertEqual(backend.rows(.scans).map { $0["id"] }, [.text(id)])
        XCTAssertEqual(backend.rows(.scans).first?["taken_at"], .text(CloudDate.text(scan.date)))
        XCTAssertEqual(backend.rows(.scanPhotos).compactMap { $0["angle"]?.text }.sorted(), ScanAngle.allCases.map(\.rawValue).sorted())
        XCTAssertEqual(backend.rows(.routineDays).map { $0["treatments"] }, [.list(["minoxidil"])])
        XCTAssertEqual(backend.rows(.portraits).count, 0)

        XCTAssertEqual(photos.keys, ScanAngle.allCases.map { "\(mia)/\(id)/\($0.rawValue).jpg" }.sorted())
        XCTAssertEqual(photos.file("\(mia)/\(id)/top.jpg"), try Data(contentsOf: store.photoURL(.top, in: scan)))
        let top = try XCTUnwrap(backend.rows(.scanPhotos).first { $0["angle"] == .text("top") })
        XCTAssertEqual(top["bytes"], .whole(try Data(contentsOf: store.photoURL(.top, in: scan)).count))
        let size = try XCTUnwrap(UIImage(data: try Data(contentsOf: store.photoURL(.top, in: scan)))).size
        XCTAssertEqual(top["width"], .whole(Int(size.width)))
        XCTAssertEqual(top["height"], .whole(Int(size.height)))
        XCTAssertGreaterThan(size.width, 0)

        // Nothing is sent twice.
        backend.forgetCalls()
        photos.forgetCalls()
        let again = await sync.run()
        XCTAssertEqual(again, .done)
        XCTAssertEqual(backend.calls, [])
        XCTAssertEqual(photos.calls, [])
    }

    func testAScanIntoAnotherStoreAsksNothing() async throws {
        let sync = makeSync()
        let samples = ScanStore(root: store.root.appending(path: "samples"))
        XCTAssertFalse(sync.asksToAgree(scanningInto: samples))
        XCTAssertTrue(sync.asksToAgree(scanningInto: store))
    }

    func testABuildWithoutACloudKeepsEverythingOnThePhone() async throws {
        let sync = CloudSync(backend: nil, photos: nil, store: store, defaults: defaults, facts: { Self.facts })
        _ = try saveScan()

        XCTAssertFalse(sync.isAvailable)
        XCTAssertFalse(sync.asksToAgree(scanningInto: store))
        sync.agree()
        sync.eraseEverything()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertFalse(sync.keepsCopy)
        XCTAssertNil(defaults.data(forKey: "recrown.cloud.v1"), "And it notes nothing down.")
    }

    // MARK: - Changes

    func testAChangedAnswerIsSentAndAnUnchangedOneIsNot() async throws {
        var profile = UserProfile.sample
        ProfileStore.save(profile, to: defaults)
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        backend.forgetCalls()

        ProfileStore.save(profile, to: defaults)
        _ = await sync.run()
        XCTAssertEqual(backend.calls, [])

        profile.goal = nil
        profile.treatments = [.finasteride]
        ProfileStore.save(profile, to: defaults)
        defaults.set(true, forKey: AppFlags.seenRatingKey)
        _ = await sync.run()

        XCTAssertEqual(backend.calls.sorted(), ["write devices 1", "write profiles 1"])
        let row = try XCTUnwrap(backend.rows(.profiles).first)
        XCTAssertEqual(row["goal"], .null, "An answer that was taken back is taken back there too.")
        XCTAssertEqual(row["treatments"], .list(["finasteride"]))
        XCTAssertEqual(backend.rows(.devices).first?["seen_rating"], .flag(true))
    }

    func testRoutineDaysFollowTheLog() async throws {
        let routine = RoutineStore(defaults: defaults)
        let first = Self.agreed, second = Self.agreed.addingTimeInterval(86_400)
        routine.toggle(.minoxidil, on: first)
        routine.toggle(.supplements, on: first)
        routine.toggle(.minoxidil, on: second)
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        XCTAssertEqual(backend.rows(.routineDays).map { $0["day"] }, [.text(RoutineLog.key(for: first)), .text(RoutineLog.key(for: second))])
        XCTAssertEqual(backend.rows(.routineDays).first?["treatments"], .list(["minoxidil", "supplements"]))

        // One more tick on the first day, and the second day's only tick taken back.
        backend.forgetCalls()
        routine.toggle(.finasteride, on: first)
        routine.toggle(.minoxidil, on: second)
        _ = await sync.run()

        XCTAssertEqual(backend.calls, ["write routine_days 1", "removeRoutineDays 1"])
        XCTAssertEqual(backend.rows(.routineDays).map { $0["day"] }, [.text(RoutineLog.key(for: first))])
        XCTAssertEqual(backend.rows(.routineDays).first?["treatments"], .list(["finasteride", "minoxidil", "supplements"]))
    }

    func testALogThatCannotBeReadRemovesNothing() async throws {
        RoutineStore(defaults: defaults).toggle(.minoxidil, on: Self.agreed)
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        XCTAssertEqual(backend.rows(.routineDays).count, 1)

        defaults.set(Data("not a log".utf8), forKey: "recrown.routine.v1")
        backend.forgetCalls()
        _ = await sync.run()

        XCTAssertEqual(backend.calls, [])
        XCTAssertEqual(backend.rows(.routineDays).count, 1)
    }

    func testAPortraitGoesOnceItIsDrawnAndAgainWhenItIsRedrawn() async throws {
        let scan = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        let key = "\(CloudRows.id(Self.mia))/\(CloudRows.id(scan.id))/ai-portrait-clear.webp"
        XCTAssertNil(photos.file(key))

        try Data("RIFF a portrait".utf8).write(to: store.portraitURL(.clear, of: scan))
        photos.forgetCalls()
        _ = await sync.run()

        XCTAssertEqual(photos.calls, ["save ai-portrait-clear.webp"])
        XCTAssertEqual(photos.file(key), Data("RIFF a portrait".utf8))
        let row = try XCTUnwrap(backend.rows(.portraits).first)
        XCTAssertEqual(row["look"], .text("clear"))
        XCTAssertEqual(row["scan_id"], .text(CloudRows.id(scan.id)))
        XCTAssertEqual(row["bytes"], .whole(15))

        try Data("RIFF a better portrait".utf8).write(to: store.portraitURL(.clear, of: scan))
        _ = await sync.run()
        XCTAssertEqual(photos.file(key), Data("RIFF a better portrait".utf8))
        XCTAssertEqual(backend.rows(.portraits).first?["bytes"], .whole(22))
    }

    func testWhatWasSentIsRememberedAcrossLaunches() async throws {
        ProfileStore.save(.sample, to: defaults)
        _ = try saveScan()
        let first = makeSync()
        first.agree()
        _ = await first.run()
        backend.forgetCalls()
        photos.forgetCalls()

        let second = makeSync()
        XCTAssertTrue(second.keepsCopy)
        let outcome = await second.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.calls, [])
        XCTAssertEqual(photos.calls, [])
    }

    func testAChangeIsSentByItself() async throws {
        ProfileStore.save(.sample, to: defaults)
        let sync = CloudSync(
            backend: backend, photos: photos, store: store, defaults: defaults,
            facts: { Self.facts }, now: { Self.agreed }, settle: .zero
        )
        sync.agree()
        await sync.settled()
        XCTAssertEqual(backend.rows(.profiles).count, 1)

        var profile = UserProfile.sample
        profile.name = "Sam"
        ProfileStore.save(profile, to: defaults)
        sync.kick()
        sync.kick()
        await sync.settled()
        XCTAssertEqual(backend.rows(.profiles).first?["name"], .text("Sam"))
    }

    // MARK: - Deleting

    func testADeletedScanIsRemovedFromTheCloud() async throws {
        let baseline = try saveScan(date: Self.agreed.addingTimeInterval(-86_400 * 30))
        let later = try saveScan(date: Self.agreed)
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        XCTAssertEqual(backend.rows(.scans).count, 2)
        XCTAssertEqual(photos.keys.count, 10)

        store.delete(later)
        sync.scanRemoved(later, from: store)
        backend.forgetCalls()
        photos.forgetCalls()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.calls, ["removeScan \(CloudRows.id(later.id))"])
        XCTAssertEqual(backend.calls, ["removeScan \(CloudRows.id(later.id))"])
        XCTAssertEqual(backend.rows(.scans).map { $0["id"] }, [.text(CloudRows.id(baseline.id))])
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
        XCTAssertTrue(photos.keys.allSatisfy { $0.contains(CloudRows.id(baseline.id)) })
    }

    func testAScanThatNeverWentLeavesNothingToRemove() async throws {
        let scan = try saveScan()
        let sync = makeSync()
        store.delete(scan)
        sync.scanRemoved(scan, from: store)
        sync.agree()
        _ = await sync.run()

        XCTAssertFalse(backend.calls.contains { $0.hasPrefix("removeScan") })
        XCTAssertEqual(photos.calls, [])
    }

    func testAScanDeletedWhileItIsBeingSentIsRemovedAgain() async throws {
        let scan = try saveScan()
        let sync = makeSync()
        sync.agree()
        photos.onSave = { [store] name in
            guard name == "left.jpg", let store else { return }
            store.delete(scan)
            sync.scanRemoved(scan, from: store)
        }
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.keys, [])
        XCTAssertEqual(backend.rows(.scans).count, 0)
        XCTAssertEqual(backend.rows(.scanPhotos).count, 0)
        XCTAssertFalse(photos.calls.contains("save right.jpg"), "Nothing more of it is sent.")
    }

    func testDeletingEverythingRemovesTheCopyAndTheSignIn() async throws {
        ProfileStore.save(.sample, to: defaults)
        RoutineStore(defaults: defaults).toggle(.minoxidil, on: Self.agreed)
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        // What "Delete all my data" does.
        store.clear()
        ProfileStore.clear(from: defaults)
        RoutineStore.clearSaved(in: defaults)
        sync.eraseEverything()
        XCTAssertFalse(sync.keepsCopy)
        XCTAssertTrue(sync.asksToAgree(scanningInto: store), "The next scan asks again.")
        backend.forgetCalls()
        photos.forgetCalls()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.calls, ["removeEverything"])
        XCTAssertEqual(backend.calls, ["removeEverything"])
        XCTAssertFalse(sync.hasLostCopy)
        XCTAssertEqual(photos.keys, [])
        for table in CloudTable.allCases {
            XCTAssertEqual(backend.rows(table).count, 0, table.rawValue)
        }
        XCTAssertNil(backend.signedIn)

        // Starting over is a new person to the cloud.
        ProfileStore.save(.sample, to: defaults)
        _ = await sync.run()
        XCTAssertNil(backend.signedIn, "Nothing goes before they agree again.")
        sync.agree()
        _ = await sync.run()
        XCTAssertEqual(backend.signedIn, Self.zoe)
        XCTAssertEqual(backend.rows(.profiles).map { $0["user_id"] }, [.text(CloudRows.id(Self.zoe))])
    }

    func testDeletingEverythingWaitsForAConnection() async throws {
        _ = try saveScan()
        let first = makeSync()
        first.agree()
        _ = await first.run()

        photos.fail("removeEverything", with: .unreachable)
        store.clear()
        first.eraseEverything()
        let offline = await first.run()
        XCTAssertEqual(offline, .later)
        XCTAssertEqual(backend.rows(.scans).count, 1)

        // Scanning again in the meantime sends nothing: the earlier copy has to go first.
        _ = try saveScan()
        first.agree()
        let stillOffline = await first.run()
        XCTAssertEqual(stillOffline, .later)
        XCTAssertEqual(backend.signedIn, Self.mia)

        // The app is opened again, with a connection.
        photos.fail("removeEverything", with: nil)
        let second = makeSync()
        let outcome = await second.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.signedIn, Self.zoe)
        XCTAssertEqual(backend.rows(.scans).map { $0["user_id"] }, [.text(CloudRows.id(Self.zoe))])
        XCTAssertTrue(photos.keys.allSatisfy { $0.hasPrefix(CloudRows.id(Self.zoe)) })
        XCTAssertEqual(photos.keys.count, 5)
    }

    func testDeletingEverythingWhileAScanIsBeingSentStopsTheRest() async throws {
        ProfileStore.save(.sample, to: defaults)
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        photos.onSave = { [store, defaults] name in
            guard name == "left.jpg", let store, let defaults else { return }
            store.clear()
            ProfileStore.clear(from: defaults)
            sync.eraseEverything()
        }
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.keys, [])
        for table in CloudTable.allCases {
            XCTAssertEqual(backend.rows(table).count, 0, table.rawValue)
        }
        XCTAssertNil(backend.signedIn)
        XCTAssertFalse(sync.keepsCopy)
    }

    func testDeletingEverythingAlsoRemovesWhatAnEarlierInstallLeft() async throws {
        // The sign-in is kept in the Keychain, which outlives the app being deleted.
        _ = try saveScan()
        let before = makeSync()
        before.agree()
        _ = await before.run()
        defaults.removePersistentDomain(forName: suite)
        store.clear()

        let after = makeSync()
        XCTAssertFalse(after.keepsCopy)
        after.eraseEverything()
        let outcome = await after.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.keys, [])
        XCTAssertEqual(backend.rows(.scans).count, 0)
        XCTAssertNil(backend.signedIn)
    }

    // MARK: - When it goes wrong

    func testWithoutAConnectionTheRestGoesLater() async throws {
        ProfileStore.save(.sample, to: defaults)
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()

        backend.fail("signIn", with: .unreachable)
        let first = await sync.run()
        XCTAssertEqual(first, .later)
        XCTAssertEqual(backend.rows(.profiles).count, 0)

        backend.fail("signIn", with: nil)
        photos.fail("save right.jpg", with: .unreachable)
        let second = await sync.run()
        XCTAssertEqual(second, .later)
        XCTAssertEqual(backend.rows(.profiles).count, 1)
        XCTAssertEqual(photos.keys.count, 2, "front and left went, and the run stopped at right.")

        photos.fail("save right.jpg", with: nil)
        photos.forgetCalls()
        let third = await sync.run()
        XCTAssertEqual(third, .done)
        XCTAssertEqual(photos.calls, ["save right.jpg", "save top.jpg", "save back.jpg"], "What went is not sent again.")
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
    }

    func testAPictureTheServiceWontTakeIsNotOfferedAgainAsItIs() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        photos.fail("save top.jpg", with: .refused(413))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.rows(.scanPhotos).count, 4)
        XCTAssertEqual(photos.calls.filter { $0 == "save top.jpg" }.count, 1)

        _ = await sync.run()
        XCTAssertEqual(photos.calls.filter { $0 == "save top.jpg" }.count, 1)

        // The next version of the app may be able to.
        photos.fail("save top.jpg", with: nil)
        var newer = Self.facts
        newer.appBuild = "3"
        _ = await makeSync(facts: newer).run()
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
        XCTAssertEqual(backend.rows(.devices).first?["app_build"], .text("3"))
    }

    func testAPictureWhoseRowIsTurnedDownIsNotSentAgainAsItIs() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        backend.fail("write scan_photos", with: .refused(0))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(photos.calls.filter { $0.hasPrefix("save") }.count, 5)
        XCTAssertEqual(backend.rows(.scanPhotos).count, 0)

        // Opening the app again doesn't send five pictures again to be turned down.
        photos.forgetCalls()
        _ = await sync.run()
        XCTAssertEqual(photos.calls, [])
        _ = await makeSync().run()
        XCTAssertEqual(photos.calls, [])

        // The next version of the app may get them through.
        backend.fail("write scan_photos", with: nil)
        var newer = Self.facts
        newer.appBuild = "3"
        _ = await makeSync(facts: newer).run()
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
    }

    func testARowTheDatabaseTurnsDownDoesNotHoldUpTheRest() async throws {
        ProfileStore.save(.sample, to: defaults)
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        backend.fail("write profiles", with: .refused(0))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.rows(.profiles).count, 0)
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
        XCTAssertEqual(backend.calls.filter { $0 == "renew" }.count, 1, "It asks once whether the sign-in still stands.")
        XCTAssertEqual(backend.signedIn, Self.mia)

        // It is tried again another time.
        backend.fail("write profiles", with: nil)
        _ = await sync.run()
        XCTAssertEqual(backend.rows(.profiles).count, 1)
    }

    func testASignInThatWasRemovedIsNotReplacedUntilThePersonAgreesAgain() async throws {
        var profile = UserProfile.sample
        ProfileStore.save(profile, to: defaults)
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        // Removed on the server, as after a request to delete everything. The phone doesn't
        // know: its token is still good for a while.
        backend.removePerson()
        profile.name = "Sam"
        ProfileStore.save(profile, to: defaults)
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertNil(backend.signedIn)
        XCTAssertEqual(backend.calls.filter { $0 == "signIn" }.count, 1, "No new person is made.")
        XCTAssertFalse(sync.keepsCopy)
        XCTAssertTrue(sync.asksToAgree(scanningInto: store))
        XCTAssertTrue(sync.hasLostCopy, "The phone can’t tell this from a sign-in that only it has lost.")
        XCTAssertEqual(backend.rows(.profiles).count, 0)
        let quiet = await sync.run()
        XCTAssertEqual(quiet, .done)
        XCTAssertNil(backend.signedIn)

        // Starting another scan under the words agrees again, as someone new to the cloud.
        sync.agree()
        _ = await sync.run()
        let zoe = CloudRows.id(Self.zoe)
        XCTAssertEqual(backend.signedIn, Self.zoe)
        XCTAssertEqual(backend.rows(.profiles).map { $0["user_id"] }, [.text(zoe)])
        XCTAssertEqual(backend.rows(.profiles).first?["name"], .text("Sam"))
        XCTAssertEqual(backend.rows(.scans).map { $0["user_id"] }, [.text(zoe)])
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
        XCTAssertEqual(photos.keys.filter { $0.hasPrefix(zoe) }.count, 5)
    }

    func testAServiceInTroubleIsNotTakenForALostSignIn() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        // The picture service turns the token down, while the sign-in is fine.
        photos.fail("save", with: .signedOut)
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .later)
        XCTAssertEqual(backend.calls.filter { $0 == "renew" }.count, 1)
        XCTAssertEqual(backend.signedIn, Self.mia, "No second person is made.")
        XCTAssertEqual(backend.calls.filter { $0 == "signIn" }.count, 1)
        XCTAssertEqual(backend.rows(.scans).count, 1)
    }

    func testASignInThePhoneLostIsNotReplacedBehindThePersonsBack() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        // Its key is gone from the phone, or the service ended the session.
        backend.loseSession()
        try Data("RIFF a portrait".utf8).write(to: store.portraitURL(.clear, of: try XCTUnwrap(store.baseline)))
        photos.forgetCalls()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.calls.filter { $0 == "signIn" }.count, 1)
        XCTAssertNil(backend.signedIn)
        XCTAssertEqual(photos.calls, [])
        XCTAssertFalse(sync.keepsCopy)
    }

    func testAPhoneThatComesBackAsSomeoneNewSendsEverythingAgain() async throws {
        ProfileStore.save(.sample, to: defaults)
        let baseline = try saveScan(date: Self.agreed.addingTimeInterval(-86_400 * 30))
        let later = try saveScan(date: Self.agreed)
        try Data("RIFF a portrait".utf8).write(to: store.portraitURL(.clear, of: baseline))
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        XCTAssertEqual(backend.rows(.scans).count, 2)
        XCTAssertEqual(photos.keys.count, 11)

        // The phone was replaced and set up from a backup: the scans came along, the sign-in
        // didn't. What the earlier sign-in wrote is still in the cloud, under the same scan ids.
        backend.loseSession()
        _ = await sync.run()
        XCTAssertFalse(sync.keepsCopy)

        sync.agree()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.signedIn, Self.zoe)
        let zoe = CloudRows.id(Self.zoe)
        func mine(_ table: CloudTable) -> [CloudRow] {
            backend.rows(table).filter { $0["user_id"] == .text(zoe) }
        }
        XCTAssertEqual(Set(mine(.scans).compactMap { $0["id"]?.text }), [CloudRows.id(baseline.id), CloudRows.id(later.id)])
        XCTAssertEqual(mine(.scanPhotos).count, 10)
        XCTAssertEqual(mine(.portraits).count, 1)
        XCTAssertEqual(mine(.profiles).count, 1)
        XCTAssertEqual(photos.keys.filter { $0.hasPrefix(zoe) }.count, 11)
        // What the earlier sign-in left can't be reached any more: it is neither written over nor removed.
        XCTAssertEqual(backend.rows(.scans).count, 4)
        XCTAssertEqual(photos.keys.count, 22)

        // Deleting a scan removes the copy this sign-in has of it, and only that.
        store.delete(later)
        sync.scanRemoved(later, from: store)
        _ = await sync.run()
        XCTAssertEqual(mine(.scans).compactMap { $0["id"]?.text }, [CloudRows.id(baseline.id)])
        XCTAssertEqual(mine(.scanPhotos).count, 5)
        XCTAssertEqual(backend.rows(.scans).count, 3)
        XCTAssertEqual(photos.keys.count, 17)
    }

    func testDeletingEverythingThatAlreadyWentThroughKeepsALaterAgreement() async throws {
        // The picture service turns away someone who is gone.
        try await eraseThatAlreadyWentThrough(pictureServiceKnows: true)
    }

    func testDeletingEverythingTheDatabaseAlreadyDidKeepsALaterAgreement() async throws {
        // Or the database is the first to say so.
        try await eraseThatAlreadyWentThrough(pictureServiceKnows: false)
    }

    /// "Delete all my data" reached the cloud, but its answer never reached the phone, and the
    /// person has started over and taken a scan before the phone found out.
    private func eraseThatAlreadyWentThrough(pictureServiceKnows: Bool) async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        store.clear()
        sync.eraseEverything()
        backend.losesTheAnswerToRemovingEverything = true
        let first = await sync.run()
        XCTAssertEqual(first, .later, "For all the phone knows, it still has to go.")
        XCTAssertEqual(photos.keys, [])
        XCTAssertEqual(backend.rows(.scans).count, 0)
        backend.losesTheAnswerToRemovingEverything = false
        if pictureServiceKnows {
            photos.fail("removeEverything", with: .signedOut)
        }
        XCTAssertFalse(sync.keepsCopy)

        let scan = try saveScan()
        sync.agree()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertTrue(sync.keepsCopy, "The agreement given since then stands.")
        XCTAssertFalse(sync.hasLostCopy, "The database had been asked: the copy went with the person.")
        XCTAssertEqual(backend.signedIn, Self.zoe)
        let zoe = CloudRows.id(Self.zoe)
        XCTAssertEqual(backend.rows(.scans).map { $0["id"] }, [.text(CloudRows.id(scan.id))])
        XCTAssertEqual(backend.rows(.scans).map { $0["user_id"] }, [.text(zoe)])
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
        XCTAssertEqual(photos.keys.count, 5)
        XCTAssertTrue(photos.keys.allSatisfy { $0.hasPrefix(zoe) })

        // And it is not asked for again at the next launch.
        backend.forgetCalls()
        photos.forgetCalls()
        let next = makeSync()
        let again = await next.run()
        XCTAssertEqual(again, .done)
        XCTAssertEqual(backend.calls, [])
        XCTAssertEqual(photos.calls, [])
        XCTAssertFalse(next.hasLostCopy)
    }

    func testDeletingEverythingThatAlreadyWentThroughSendsNothingWithoutANewAgreement() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        sync.eraseEverything()
        backend.losesTheAnswerToRemovingEverything = true
        let first = await sync.run()
        XCTAssertEqual(first, .later)
        backend.losesTheAnswerToRemovingEverything = false
        photos.fail("removeEverything", with: .signedOut)
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertNil(backend.signedIn)
        XCTAssertEqual(backend.calls.filter { $0 == "signIn" }.count, 1, "No new person is made.")
        XCTAssertFalse(sync.keepsCopy)
        XCTAssertFalse(sync.hasLostCopy)
        XCTAssertTrue(sync.asksToAgree(scanningInto: store))
        XCTAssertEqual(photos.keys, [])
        for table in CloudTable.allCases {
            XCTAssertEqual(backend.rows(table).count, 0, table.rawValue)
        }
    }

    // MARK: - A copy out of reach

    func testACopyThePhoneCanNoLongerReachIsRemembered() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()
        XCTAssertFalse(sync.hasLostCopy)

        // The phone was set up from a backup: the scans came along, the sign-in didn't.
        backend.loseSession()
        _ = await sync.run()

        XCTAssertFalse(sync.keepsCopy)
        XCTAssertTrue(sync.hasLostCopy, "What the earlier sign-in wrote is still there.")
        XCTAssertEqual(backend.rows(.scans).count, 1)
        XCTAssertEqual(photos.keys.count, 5)
        XCTAssertTrue(makeSync().hasLostCopy, "Also at the next launch.")

        // Neither agreeing again nor deleting everything reaches that copy, so it stays said.
        sync.agree()
        _ = await sync.run()
        XCTAssertTrue(sync.keepsCopy)
        XCTAssertTrue(sync.hasLostCopy)
        XCTAssertEqual(backend.rows(.scans).count, 2)
        sync.eraseEverything()
        let outcome = await sync.run()
        XCTAssertEqual(outcome, .done)
        XCTAssertTrue(sync.hasLostCopy)
        XCTAssertEqual(backend.rows(.scans).map { $0["user_id"] }, [.text(CloudRows.id(Self.mia))], "Only the copy it could reach went.")
        XCTAssertEqual(photos.keys.count, 5)
        XCTAssertTrue(makeSync().hasLostCopy)
    }

    func testDeletingEverythingWithoutASignInSaysWhatItCouldNotReach() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        // The sign-in is gone before the phone has noticed, and the person deletes everything.
        backend.loseSession()
        store.clear()
        sync.eraseEverything()
        backend.forgetCalls()
        photos.forgetCalls()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done, "There is nothing it can do, now or later.")
        XCTAssertTrue(sync.hasLostCopy)
        XCTAssertEqual(backend.calls, [])
        XCTAssertEqual(photos.calls, [])
        XCTAssertEqual(backend.rows(.scans).count, 1, "The copy is still there.")
        XCTAssertEqual(photos.keys.count, 5)
        XCTAssertNil(backend.signedIn, "And no sign-in is made to look for it.")

        // It isn't looked for again, and it stays said.
        let next = makeSync()
        let again = await next.run()
        XCTAssertEqual(again, .done)
        XCTAssertEqual(backend.calls, [])
        XCTAssertTrue(next.hasLostCopy)
    }

    func testAPersonTheCloudNoLongerKnowsMayHaveLeftACopy() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        _ = await sync.run()

        // Removed on the server without the phone having asked, as after a request by email.
        // The picture service turns away someone it no longer knows. The phone can't tell
        // that from a sign-in that was only ended: it says what may be the case.
        try await photos.removeEverything(token: backend.token())
        backend.removePerson()
        photos.fail("removeEverything", with: .signedOut)
        sync.eraseEverything()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertNil(backend.signedIn)
        XCTAssertTrue(sync.hasLostCopy)
    }

    func testDeletingEverythingWithNothingKeptLosesNothing() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.eraseEverything()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertFalse(sync.hasLostCopy)
        XCTAssertEqual(backend.calls, [])
        XCTAssertFalse(makeSync().hasLostCopy)
    }

    func testAPhoneSignedInAsSomeoneElseThanItsMarksAreAboutSaysSo() async throws {
        ProfileStore.save(.sample, to: defaults)
        _ = try saveScan()
        let before = makeSync()
        before.agree()
        _ = await before.run()

        // What the app remembers came from another phone's backup, while this phone's
        // Keychain holds a sign-in of its own.
        backend.loseSession()
        _ = try await backend.signIn()
        XCTAssertEqual(backend.signedIn, Self.zoe)
        let sync = makeSync()
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertTrue(sync.keepsCopy, "The agreement came along.")
        XCTAssertTrue(sync.hasLostCopy, "The copy the marks were about is out of reach.")
        let zoe = CloudValue.text(CloudRows.id(Self.zoe))
        XCTAssertEqual(backend.rows(.scans).filter { $0["user_id"] == zoe }.count, 1)
        XCTAssertEqual(backend.rows(.scanPhotos).filter { $0["user_id"] == zoe }.count, 5)
        XCTAssertEqual(backend.rows(.scans).count, 2)
    }

    func testAScanTheDatabaseTurnsDownSendsNoPictures() async throws {
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        backend.fail("write scans", with: .refused(0))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .done)
        XCTAssertEqual(backend.calls.filter { $0.hasPrefix("write scans") }.count, 1, "Once in a run.")
        XCTAssertEqual(photos.calls, [])
        XCTAssertEqual(backend.rows(.devices).count, 1)
    }

    // MARK: - Rows

    func testAProfileBecomesARowWithEveryAnswerNamed() {
        var profile = UserProfile()
        profile.name = "  " + String(repeating: "é", count: 100) + "  "
        profile.zones = [.crown, .midScalp]
        profile.zonesUnsure = true
        profile.createdAt = Self.agreed
        let row = CloudRows.profile(profile, person: Self.mia)

        XCTAssertEqual(Set(row.keys), [
            "user_id", "name", "gender", "age", "concerns", "zones", "zones_unsure", "duration", "family_history",
            "treatments", "goal", "cadence", "reminders_enabled", "hair_type", "hair_length", "shedding", "scalp_feel",
            "wash_rhythm", "styling", "stress", "check_habit", "mindshare", "tracking_span", "started_at",
        ])
        XCTAssertEqual(row["user_id"], .text("11111111-1111-4111-8111-111111111111"))
        XCTAssertEqual(row["name"], .text(String(repeating: "é", count: 80)), "No longer than the column takes.")
        XCTAssertEqual(row["gender"], .null)
        XCTAssertEqual(row["zones"], .list([ScalpZone.crown.rawValue, ScalpZone.midScalp.rawValue].sorted()))
        XCTAssertEqual(row["zones_unsure"], .flag(true))
        XCTAssertEqual(row["cadence"], .text("monthly"))
        XCTAssertEqual(row["concerns"], .list([]))
        XCTAssertEqual(row["started_at"], .text("2027-01-15T08:00:00.000000Z"))

        let answers = UserProfile.sample
        let sample = CloudRows.profile(answers, person: Self.mia)
        XCTAssertEqual(sample["age"], .text("from25to34"))
        XCTAssertEqual(sample["family_history"], .text("mothersSide"))
        XCTAssertNotEqual(CloudRows.digest(sample), CloudRows.digest(row))
        XCTAssertEqual(CloudRows.digest(sample), CloudRows.digest(CloudRows.profile(answers, person: Self.mia)))
        XCTAssertNotEqual(CloudRows.digest(sample), CloudRows.digest(CloudRows.profile(answers, person: Self.zoe)))
    }

    func testARowIsWrittenTheWayTheDatabaseReadsIt() throws {
        let row: CloudRow = ["a": .text("x"), "b": .number(0.5), "c": .whole(3), "d": .flag(true), "e": .list(["y"]), "f": .null]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(
            String(decoding: try encoder.encode(row), as: UTF8.self),
            #"{"a":"x","b":0.5,"c":3,"d":true,"e":["y"],"f":null}"#
        )
        XCTAssertEqual(CloudValue(Double.nan), .null, "Not a number can't be written.")
        XCTAssertEqual(CloudValue(nil as String?), .null)
    }

    func testMomentsAreWrittenToTheMicrosecondInUTC() {
        XCTAssertEqual(CloudDate.text(Date(timeIntervalSince1970: 1_800_000_000)), "2027-01-15T08:00:00.000000Z")
        XCTAssertEqual(CloudDate.text(Date(timeIntervalSince1970: 1_800_000_000.25)), "2027-01-15T08:00:00.250000Z")
        XCTAssertEqual(CloudDate.text(Date(timeIntervalSince1970: 1_800_000_000.9999999)), "2027-01-15T08:00:01.000000Z")
        XCTAssertEqual(CloudDate.text(Date(timeIntervalSince1970: 0.5)), "1970-01-01T00:00:00.500000Z")
    }

    func testRoutineDaysAreOnTheGregorianCalendar() {
        let gregorian = Calendar(identifier: .gregorian)
        XCTAssertEqual(CloudDate.day("2026-12-23", calendar: gregorian), "2026-12-23")
        // A phone set to the Buddhist calendar names the same day 543 years on.
        let buddhist = Calendar(identifier: .buddhist)
        XCTAssertEqual(CloudDate.day("2569-12-23", calendar: buddhist), "2026-12-23")
        // A key written before the phone's calendar was changed still reads as the day it was.
        XCTAssertEqual(CloudDate.day("2026-12-23", calendar: buddhist), "2026-12-23")
        for key in ["", "today", "2026-12", "2026-13-01", "2026-02-30", "0000-00-00", "2026-12-23-1", "x-2026-12-23", "+2026-12-23", "2026-12-", "1999-12-23", "20261-12-23"] {
            XCTAssertNil(CloudDate.day(key, calendar: gregorian), key)
            XCTAssertNil(CloudDate.day(key, calendar: buddhist), key)
        }

        var log = RoutineLog()
        let day = Self.agreed
        log.toggle(.supplements, on: day, calendar: gregorian)
        log.toggle(.minoxidil, on: day, calendar: gregorian)
        log.toggle(.finasteride, on: day.addingTimeInterval(86_400), calendar: gregorian)
        log.toggle(.finasteride, on: day.addingTimeInterval(86_400), calendar: gregorian)
        XCTAssertEqual(CloudRows.routine(log, calendar: gregorian), [RoutineLog.key(for: day, calendar: gregorian): ["minoxidil", "supplements"]])
    }

    func testAPhotoRowCarriesWhatWasMeasured() throws {
        let scan = try saveScan()
        let photo = try XCTUnwrap(scan.photos.first { $0.angle == .left })
        let picture = try Data(contentsOf: store.photoURL(.left, in: scan))
        let row = CloudRows.photo(photo, picture: picture, of: scan, person: Self.mia)

        XCTAssertEqual(row["scan_id"], .text(scan.id.uuidString.lowercased()))
        XCTAssertEqual(row["angle"], .text("left"))
        XCTAssertEqual(row["sharpness"], CloudValue(photo.quality?.sharpness))
        XCTAssertNotEqual(row["sharpness"], .null)
        XCTAssertEqual(row["bytes"], .whole(picture.count))

        let unmeasured = CloudRows.photo(ScanPhoto(angle: .left, quality: nil), picture: Data("not a picture".utf8), of: scan, person: Self.mia)
        XCTAssertEqual(unmeasured["highlights"], .null)
        XCTAssertEqual(unmeasured["width"], .null)
        XCTAssertEqual(CloudRows.fileName(ScanAngle.left), "left.jpg")
        XCTAssertEqual(CloudRows.fileName(PortraitLook.clearLeft), "ai-portrait-clearLeft.webp")
        XCTAssertEqual(store.portraitURL(.clearLeft, of: scan).lastPathComponent, CloudRows.fileName(PortraitLook.clearLeft))
        XCTAssertEqual(store.photoURL(.left, in: scan).lastPathComponent, CloudRows.fileName(ScanAngle.left))
    }

    // MARK: - Settings and the picture service

    func testABuildNeedsAllThreeValuesToHaveACloud() {
        let values = [
            CloudConfig.databaseHostName: " project.supabase.co ",
            CloudConfig.keyName: "sb_publishable_test",
            CloudConfig.photoHostName: "photos.example.workers.dev",
        ]
        let config = CloudConfig.make { values[$0] }
        XCTAssertEqual(config?.database.absoluteString, "https://project.supabase.co")
        XCTAssertEqual(config?.photos.absoluteString, "https://photos.example.workers.dev")
        XCTAssertEqual(config?.key, "sb_publishable_test")

        for name in values.keys {
            var missing = values
            missing[name] = ""
            XCTAssertNil(CloudConfig.make { missing[$0] }, name)
        }
        var slashed = values
        slashed[CloudConfig.photoHostName] = "https://photos.example.workers.dev"
        XCTAssertNil(CloudConfig.make { slashed[$0] }, "Only a host name is taken.")
    }

    func testThePictureServiceIsAskedTheWayTheWorkerAnswers() async throws {
        let sent = Sent()
        let scan = UUID(uuidString: "AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA")!
        let service = WorkerPhotos(baseURL: URL(string: "https://photos.test")!) { request, body in
            sent.add(request, body)
            return (Data(), HTTPURLResponse(url: request.url!, statusCode: sent.status, httpVersion: nil, headerFields: nil)!)
        }

        try await service.save(Data([1, 2, 3]), as: "front.jpg", scan: scan, token: "abc")
        try await service.save(Data([4]), as: "ai-portrait-clear.webp", scan: scan, token: "abc")
        try await service.removeScan(scan, token: "abc")
        try await service.removeEverything(token: "abc")

        XCTAssertEqual(sent.requests.map { "\($0.httpMethod ?? "") \($0.url?.absoluteString ?? "")" }, [
            "PUT https://photos.test/scans/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/front.jpg",
            "PUT https://photos.test/scans/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/ai-portrait-clear.webp",
            "DELETE https://photos.test/scans/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
            "DELETE https://photos.test/scans",
        ])
        XCTAssertTrue(sent.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "Bearer abc" })
        XCTAssertEqual(sent.requests.map { $0.value(forHTTPHeaderField: "Content-Type") }, ["image/jpeg", "image/webp", nil, nil])
        XCTAssertEqual(sent.bodies, [Data([1, 2, 3]), Data([4]), nil, nil])

        for (status, failure) in [
            (400, CloudFailure.refused(400)), (413, .refused(413)), (401, .signedOut), (403, .signedOut),
            (404, .unreachable), (429, .unreachable), (503, .unreachable),
        ] {
            sent.status = status
            do {
                try await service.save(Data([1]), as: "front.jpg", scan: scan, token: "abc")
                XCTFail("\(status) is not a success")
            } catch {
                XCTAssertEqual(error as? CloudFailure, failure, "\(status)")
            }
        }

        let offline = WorkerPhotos(baseURL: URL(string: "https://photos.test")!) { _, _ in throw URLError(.notConnectedToInternet) }
        do {
            try await offline.removeEverything(token: "abc")
            XCTFail("There is no connection")
        } catch {
            XCTAssertEqual(error as? CloudFailure, .unreachable)
        }
    }

    func testTheRealBackendContactsNobodyUntilItIsUsed() async throws {
        // A sign-in an earlier install left in the Keychain, long run out. The SDK renews one
        // like it as soon as its client exists, which must not be before the person has agreed.
        let storage = MemoryStorage()
        let user = User(id: Self.mia, appMetadata: [:], userMetadata: [:], aud: "authenticated", createdAt: Self.agreed, updatedAt: Self.agreed, isAnonymous: true)
        let old = Session(accessToken: "old", tokenType: "bearer", expiresIn: 3600, expiresAt: Self.agreed.timeIntervalSince1970 - 86_400 * 400, refreshToken: "old-refresh", user: user)
        try storage.store(key: "sb-project-auth-token", value: JSONEncoder().encode(old))
        let config = try XCTUnwrap(CloudConfig.make { name in
            [CloudConfig.databaseHostName: "project.supabase.co", CloudConfig.keyName: "sb_publishable_test", CloudConfig.photoHostName: "photos.example.workers.dev"][name]
        })
        let asked = Asked()
        let backend = SupabaseBackend(config: config, storage: storage, session: asked.session)

        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(asked.paths, [], "Making it reaches nobody.")

        // Asking it something is what finds the sign-in and renews it.
        _ = try? await backend.person()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(asked.paths.contains("/auth/v1/token"), "\(asked.paths)")
        XCTAssertTrue(asked.hosts.allSatisfy { $0 == "project.supabase.co" })
    }

    func testAnErrorWithoutAnAnswerMeansLater() {
        XCTAssertEqual(SupabaseBackend.failure(URLError(.timedOut)), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(CancellationError()), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(CloudFailure.refused(409)), .refused(409))
    }

    func testTheDatabaseTurnsARowDownOnlyForWhatTheRowIs() throws {
        func database(_ code: String?) -> PostgrestError {
            PostgrestError(code: code, message: "")
        }
        // A value it doesn't take, a rule the row breaks, a row that isn't this person's.
        for code in ["22001", "22P02", "23502", "23503", "23505", "23514", "42501"] {
            XCTAssertEqual(SupabaseBackend.failure(database(code)), .refused(0), code)
        }
        // Trouble that passes: no connection to the database, no room, read-only for a while, a
        // clash with another write, a table or column this version doesn't find. And an answer
        // with no code at all, as a gateway in front of the database gives.
        for code in [nil, "PGRST000", "PGRST002", "08006", "53300", "57014", "25006", "40001", "40P01", "XX000", "42P01", "42703", "42P10", "PGRST202", "PGRST204"] {
            XCTAssertEqual(SupabaseBackend.failure(database(code)), .unreachable, code ?? "no code")
        }
        // The database wouldn't take the token. Whether the sign-in is gone, the sign-in service tells.
        for code in ["PGRST301", "PGRST302", "PGRST303"] {
            XCTAssertEqual(SupabaseBackend.failure(database(code)), .signedOut, code)
        }

        let url = try XCTUnwrap(URL(string: "https://project.supabase.co"))
        for status in [400, 401, 404, 413, 429, 500, 503] {
            let answer = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            XCTAssertEqual(SupabaseBackend.failure(HTTPError(data: Data("<html>".utf8), response: answer)), .unreachable, "\(status)")
        }
    }

    func testASignInIsGoneOnlyWhenTheServiceSaysSo() throws {
        let url = try XCTUnwrap(URL(string: "https://project.supabase.co"))
        func auth(_ code: ErrorCode, _ status: Int) throws -> AuthError {
            let answer = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return .api(message: "", errorCode: code, underlyingData: Data(), underlyingResponse: answer)
        }

        // What the SDK makes of a session or a refresh token the service no longer has.
        XCTAssertEqual(SupabaseBackend.failure(AuthError.sessionMissing), .signedOut)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.userNotFound, 404)), .signedOut)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.userBanned, 400)), .signedOut)

        // Trouble at the service, or with the app's own key, says nothing about the person.
        XCTAssertEqual(SupabaseBackend.failure(try auth(.overRequestRateLimit, 429)), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.unexpectedFailure, 500)), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.noAuthorization, 401)), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.badJWT, 403)), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(AuthError.refreshDiscarded), .unreachable)

        // While signing in there is no sign-in to lose: being turned down then is only that.
        XCTAssertEqual(SupabaseBackend.failure(try auth(.anonymousProviderDisabled, 422), signingIn: true), .refused(422))
        XCTAssertEqual(SupabaseBackend.failure(try auth(.overRequestRateLimit, 429), signingIn: true), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(try auth(.unexpectedFailure, 503), signingIn: true), .unreachable)
        XCTAssertEqual(SupabaseBackend.failure(URLError(.notConnectedToInternet), signingIn: true), .unreachable)
    }

    func testSigningInBeingTurnedDownIsTriedAgainLater() async throws {
        // As while anonymous sign-ins are switched off in the project.
        _ = try saveScan()
        let sync = makeSync()
        sync.agree()
        backend.fail("signIn", with: .refused(422))
        let outcome = await sync.run()

        XCTAssertEqual(outcome, .later)
        XCTAssertTrue(sync.keepsCopy, "The agreement stands.")
        XCTAssertEqual(photos.calls, [])

        backend.fail("signIn", with: nil)
        let next = await sync.run()
        XCTAssertEqual(next, .done)
        XCTAssertEqual(backend.rows(.scanPhotos).count, 5)
    }

    // MARK: - The app and the database agree

    func testEveryRowIsWrittenOverTheKeyTheDatabaseDeclares() throws {
        let tables = try Self.declaredTables()
        for table in CloudTable.allCases {
            let declared = try XCTUnwrap(tables[table.rawValue], table.rawValue)
            XCTAssertEqual(table.key, declared.key.joined(separator: ","), table.rawValue)
            XCTAssertEqual(FakeBackend.keys[table], declared.key, "The stand-in keeps \(table.rawValue) as the database does.")
            XCTAssertEqual(declared.key.first, "user_id", "Every key starts with the person.")
        }
    }

    func testEveryColumnTheAppWritesIsInTheDatabase() throws {
        let tables = try Self.declaredTables()
        let scan = try saveScan()
        let photo = try XCTUnwrap(scan.photos.first)
        let rows: [CloudTable: CloudRow] = [
            .devices: CloudRows.device(Self.facts, flags: AppFlags(), agreedAt: Self.agreed, person: Self.mia),
            .profiles: CloudRows.profile(.sample, person: Self.mia),
            .scans: CloudRows.scan(scan, person: Self.mia),
            .scanPhotos: CloudRows.photo(photo, picture: Data([1]), of: scan, person: Self.mia),
            .portraits: CloudRows.portrait(.clear, picture: Data([1]), of: scan, person: Self.mia),
            .routineDays: CloudRows.routineDay("2027-01-15", treatments: ["minoxidil"], person: Self.mia),
        ]
        for table in CloudTable.allCases {
            let declared = try XCTUnwrap(tables[table.rawValue], table.rawValue)
            let written = Set(try XCTUnwrap(rows[table]).keys)
            XCTAssertEqual(written.subtracting(declared.columns), [], "\(table.rawValue) has no such column.")
            XCTAssertTrue(written.isSuperset(of: declared.key), "\(table.rawValue) is written with its whole key.")
            XCTAssertFalse(written.contains("path"), "The database works that one out itself.")
        }
        // The names the pictures have are the ones the database and the picture service take.
        let sql = try Self.migration()
        for angle in ScanAngle.allCases {
            XCTAssertTrue(sql.contains("'\(angle.rawValue)'"), angle.rawValue)
        }
        for look in PortraitLook.allCases {
            XCTAssertTrue(sql.contains("'\(look.rawValue)'"), look.rawValue)
        }
        let worker = try String(contentsOf: Self.repository.appending(path: "cloudflare/photo-worker/worker.js"), encoding: .utf8)
        for name in ScanAngle.allCases.map(CloudRows.fileName) + PortraitLook.allCases.map(CloudRows.fileName) {
            XCTAssertTrue(worker.contains("'\(name)'"), name)
        }
    }

    /// The folder this file was built from: the tests run on this Mac, next to it.
    private static let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    private static func migration() throws -> String {
        let folder = repository.appending(path: "supabase/migrations")
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else {
            throw XCTSkip("The database's description isn't on this machine.")
        }
        return try names.filter { $0.hasSuffix(".sql") }.sorted()
            .map { try String(contentsOf: folder.appending(path: $0), encoding: .utf8) }
            .joined(separator: "\n")
    }

    /// The columns and the key of each table, read from `supabase/migrations`.
    private static func declaredTables() throws -> [String: (columns: Set<String>, key: [String])] {
        let sql = try migration()
        var tables: [String: (columns: Set<String>, key: [String])] = [:]
        for part in sql.components(separatedBy: "create table public.").dropFirst() {
            guard let open = part.firstIndex(of: "("), let end = part.range(of: "\n);") else { continue }
            let name = part[..<open].trimmingCharacters(in: .whitespaces)
            var columns: Set<String> = []
            var key: [String] = []
            for line in part[part.index(after: open)..<end.lowerBound].split(separator: "\n") {
                let line = line.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("primary key (") {
                    key = line.dropFirst("primary key (".count).prefix { $0 != ")" }
                        .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                } else if let column = line.split(separator: " ").first.map(String.init),
                          !line.hasPrefix("--"), !["foreign", "unique", "check", "constraint"].contains(column) {
                    columns.insert(column)
                    if line.contains(" primary key") {
                        key = [column]
                    }
                }
            }
            tables[name] = (columns, key)
        }
        return tables
    }

    // MARK: - What the pages say

    func testThePagesSayWhereTheDataIs() {
        XCTAssertTrue(ProfileView.dataNote(inCloud: false).contains("stored on this iPhone, and there’s no account"))
        XCTAssertTrue(ProfileView.dataNote(inCloud: true).contains("stored on this iPhone and in Recrown’s cloud storage"))
        XCTAssertFalse(ProfileView.dataNote(inCloud: true).contains("there’s no account."))
        for inCloud in [false, true] {
            XCTAssertTrue(ProfileView.dataNote(inCloud: inCloud).contains("sent to OpenAI"))
            XCTAssertTrue(ProfileView.deleteNote(inCloud: inCloud).contains("A subscription isn’t cancelled by this."))
        }
        XCTAssertTrue(ProfileView.deleteNote(inCloud: false).contains("removed from this iPhone, and Recrown starts over"))
        XCTAssertTrue(ProfileView.deleteNote(inCloud: true).contains("removed from this iPhone and from Recrown’s cloud storage"))
        XCTAssertTrue(ProfileView.dataNote(inCloud: true).contains("Your photos, name, answers, plan and routine log"))
        XCTAssertEqual(ScanDetailView.deleteNote(inCloud: false), "Its photos are removed from this iPhone. This can’t be undone.")
        XCTAssertTrue(ScanDetailView.deleteNote(inCloud: true).contains("and from Recrown’s cloud storage"))
        // The copy can only go while the phone is online, and only the app asks for it.
        let offline = "If you’re offline, the cloud copy is removed the next time you open Recrown with a connection, so keep the app until then."
        XCTAssertTrue(ProfileView.deleteNote(inCloud: true).contains(offline))
        XCTAssertTrue(ScanDetailView.deleteNote(inCloud: true).hasSuffix(offline))
        XCTAssertFalse(ProfileView.deleteNote(inCloud: false).contains("cloud"))
        // "Stays" is only said by a build that keeps no copy at all.
        XCTAssertEqual(NameEditor.note(inCloud: false), "It stays on this iPhone.")
        XCTAssertEqual(
            NameEditor.note(inCloud: false, asksLater: true),
            "It’s stored on this iPhone. Once you take a scan, a copy is kept in Recrown’s cloud storage too."
        )
        for asksLater in [false, true] {
            XCTAssertEqual(NameEditor.note(inCloud: true, asksLater: asksLater), "It’s stored with your plan, on this iPhone and in Recrown’s cloud storage.")
        }
    }

    func testThePagesSayWhenAnEarlierCopyIsOutOfReach() {
        let lost = "An earlier copy may still be in Recrown’s cloud storage, where this iPhone can no longer reach it. To have it removed, write to us. The privacy policy says how."
        XCTAssertEqual(CloudSync.lostNote, lost)
        for inCloud in [false, true] {
            XCTAssertTrue(ProfileView.dataNote(inCloud: inCloud, lostEarlier: true).hasSuffix(lost))
            XCTAssertFalse(ProfileView.dataNote(inCloud: inCloud).contains("earlier copy"))
            // Deleting everything can't remove what the phone can't reach, and says so first.
            let delete = ProfileView.deleteNote(inCloud: inCloud, lostEarlier: true)
            XCTAssertTrue(delete.contains("can’t be reached from this iPhone, so this doesn’t remove it. To have it removed, write to us."))
            XCTAssertTrue(delete.hasSuffix("A subscription isn’t cancelled by this."))
            XCTAssertFalse(ProfileView.deleteNote(inCloud: inCloud).contains("earlier copy"))
        }
        XCTAssertTrue(ProfileView.dataNote(inCloud: false, lostEarlier: true).contains("stored on this iPhone, and there’s no account."))
    }

    func testThisBuildKnowsWhereItsCloudIs() {
        // The tests run inside the app as it was built. The website and the App Store listing
        // say a copy is kept in the cloud: a build with one of the three values empty keeps none.
        XCTAssertNotNil(
            CloudConfig.current,
            "Fill in CLOUD_DATABASE_HOST, CLOUD_DATABASE_KEY and CLOUD_PHOTO_HOST in Config/Recrown.xcconfig, or take the cloud copy out of the website and the listing before this build ships."
        )
    }

    func testStartingAScanSaysWhatItAgreesTo() {
        XCTAssertFalse(ScanAgreement().isAsked)
        let copy = ScanAgreement(keepsCopy: true)
        XCTAssertTrue(copy.isAsked)
        XCTAssertTrue(copy.sentence.hasPrefix("By tapping Start scan, you agree"))
        XCTAssertTrue(copy.sentence.contains("stored in Recrown’s cloud storage"))
        XCTAssertFalse(copy.sentence.contains("OpenAI"), "A later scan's photos are not sent there.")
        // Everything the copy holds is named, the name and the answers about health among it.
        XCTAssertEqual(
            copy.sentence,
            "By tapping Start scan, you agree that your photos, name, answers about your hair and health, routine log and basic iPhone details are stored in Recrown’s cloud storage."
        )

        let both = ScanAgreement(sendsPhotos: true, keepsCopy: true)
        XCTAssertTrue(both.sentence.contains("\(ScanAgreement.kept) are stored in Recrown’s cloud storage"))
        XCTAssertTrue(both.sentence.contains("OpenAI, an outside AI service"))

        let portraits = ScanAgreement(sendsPhotos: true)
        XCTAssertFalse(portraits.sentence.contains("cloud"))
        XCTAssertTrue(portraits.sentence.contains("OpenAI, an outside AI service"))
    }

    // MARK: - Stand-ins

    private func makeSync(facts: DeviceFacts = CloudTests.facts) -> CloudSync {
        CloudSync(
            backend: backend, photos: photos, store: store, defaults: defaults,
            facts: { facts }, now: { Self.agreed }, runsByItself: false
        )
    }

    private func saveScan(date: Date = Date(timeIntervalSince1970: 1_790_000_000)) throws -> Scan {
        XCTAssertEqual(Self.shots.count, ScanAngle.allCases.count)
        return try store.save(Self.shots, date: date)
    }

    private nonisolated final class Sent: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [(URLRequest, Data?)] = []
        private var answer = 204

        var requests: [URLRequest] { lock.withLock { all.map(\.0) } }
        var bodies: [Data?] { lock.withLock { all.map(\.1) } }
        var status: Int {
            get { lock.withLock { answer } }
            set { lock.withLock { answer = newValue } }
        }
        func add(_ request: URLRequest, _ body: Data?) { lock.withLock { all.append((request, body)) } }
    }
}

/// The Keychain, standing in.
private nonisolated final class MemoryStorage: AuthLocalStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Data] = [:]

    func store(key: String, value: Data) throws { lock.withLock { values[key] = value } }
    func retrieve(key: String) throws -> Data? { lock.withLock { values[key] } }
    func remove(key: String) throws { lock.withLock { values[key] = nil } }
}

/// A network that reaches nobody and notes who it was asked to reach. One at a time: what was
/// noted before is forgotten when a new one is made.
private nonisolated final class Asked: @unchecked Sendable {
    let session: URLSession

    init() {
        Noting.forget()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Noting.self]
        session = URLSession(configuration: configuration)
    }

    var paths: [String] { Noting.requests.map { $0.url?.path ?? "" } }
    var hosts: [String] { Noting.requests.map { $0.url?.host ?? "" } }

    final class Noting: URLProtocol, @unchecked Sendable {
        private static let lock = NSLock()
        nonisolated(unsafe) private static var noted: [URLRequest] = []

        static var requests: [URLRequest] { lock.withLock { noted } }
        static func forget() { lock.withLock { noted = [] } }

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            Self.lock.withLock { Self.noted.append(request) }
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        }

        override func stopLoading() {}
    }
}

private nonisolated extension CloudValue {
    var text: String? {
        if case .text(let text) = self { text } else { nil }
    }
}

/// The database, standing in: it keeps the rows it is given the way the real one would, and can
/// be told to fail.
private nonisolated final class FakeBackend: CloudBackend, @unchecked Sendable {
    private let lock = NSLock()
    /// The people a new sign-in becomes, in turn.
    private var waiting: [UUID]
    private var current: UUID?
    /// Removed on the server, while the phone still holds its token.
    private var isGone = false
    private var tables: [CloudTable: [String: CloudRow]] = [:]
    private var log: [String] = []
    private var failures: [String: CloudFailure] = [:]
    private var losesAnswer = false

    /// What tells one row from another, as `supabase/migrations` declares it. A test checks
    /// that against the file.
    static let keys: [CloudTable: [String]] = [
        .devices: ["user_id"],
        .profiles: ["user_id"],
        .scans: ["user_id", "id"],
        .scanPhotos: ["user_id", "scan_id", "angle"],
        .portraits: ["user_id", "scan_id", "look"],
        .routineDays: ["user_id", "day"],
    ]

    init(people: [UUID]) {
        waiting = people
    }

    // What a test looks at and sets up.

    var calls: [String] { lock.withLock { log } }
    var signedIn: UUID? { lock.withLock { current } }

    /// The phone no longer has a sign-in the service takes.
    func loseSession() {
        lock.withLock {
            current = nil
            isGone = false
        }
    }

    func rows(_ table: CloudTable) -> [CloudRow] {
        lock.withLock { (tables[table] ?? [:]).sorted { $0.key < $1.key }.map(\.value) }
    }

    func forgetCalls() {
        lock.withLock { log = [] }
    }

    /// Makes the calls that start with `call` fail. Nil lets them through again.
    func fail(_ call: String, with failure: CloudFailure?) {
        lock.withLock { failures[call] = failure }
    }

    /// True makes removing everything do its work without the answer reaching the phone.
    var losesTheAnswerToRemovingEverything: Bool {
        get { lock.withLock { losesAnswer } }
        set { lock.withLock { losesAnswer = newValue } }
    }

    /// Removes the signed-in person on the server, with their rows.
    func removePerson() {
        lock.withLock {
            isGone = true
            removeRows(of: current)
        }
    }

    // The backend itself.

    func person() async throws -> UUID? {
        lock.withLock { current }
    }

    func signIn() async throws -> UUID {
        try lock.withLock {
            if let current { return current }
            try note("signIn")
            let person = waiting.isEmpty ? UUID() : waiting.removeFirst()
            current = person
            isGone = false
            return person
        }
    }

    func token() async throws -> String {
        try lock.withLock {
            guard let current else { throw CloudFailure.signedOut }
            return "token-" + CloudRows.id(current)
        }
    }

    func renew() async throws {
        try lock.withLock {
            try note("renew")
            if current == nil || isGone { throw CloudFailure.signedOut }
        }
    }

    func write(_ rows: [CloudRow], to table: CloudTable) async throws {
        try lock.withLock {
            try note("write \(table.rawValue) \(rows.count)")
            // The rows of someone who isn't there hang on nothing.
            guard let current, !isGone else { throw CloudFailure.refused(0) }
            let me = CloudRows.id(current)
            let columns = Self.keys[table] ?? []
            // A row is written over the one with the same key. Named by other columns than the
            // table's own, the database finds none to write it over.
            guard table.key == columns.joined(separator: ",") else { throw CloudFailure.refused(0) }
            for row in rows {
                // Nobody writes a row as somebody else.
                guard row["user_id"] == .text(me) else { throw CloudFailure.refused(0) }
                // A picture hangs on a scan of the same person.
                if table == .scanPhotos || table == .portraits {
                    guard let scan = row["scan_id"]?.text, tables[.scans]?["\(me)|\(scan)"] != nil else { throw CloudFailure.refused(0) }
                }
                let key = columns.map { row[$0]?.text ?? "" }.joined(separator: "|")
                tables[table, default: [:]][key] = row
            }
        }
    }

    func removeScan(_ id: UUID) async throws {
        try lock.withLock {
            let id = CloudRows.id(id)
            try note("removeScan \(id)")
            // Only the person's own scan of that id goes, with its pictures' rows.
            guard let current else { return }
            let me = CloudValue.text(CloudRows.id(current))
            tables[.scans] = tables[.scans]?.filter { $0.value["user_id"] != me || $0.value["id"] != .text(id) }
            for table in [CloudTable.scanPhotos, .portraits] {
                tables[table] = tables[table]?.filter { $0.value["user_id"] != me || $0.value["scan_id"] != .text(id) }
            }
        }
    }

    func removeRoutineDays(_ days: [String]) async throws {
        try lock.withLock {
            try note("removeRoutineDays \(days.count)")
            guard let current else { return }
            let me = CloudValue.text(CloudRows.id(current))
            tables[.routineDays] = tables[.routineDays]?.filter { row in
                row.value["user_id"] != me || !days.contains { row.value["day"] == .text($0) }
            }
        }
    }

    func removeEverything() async throws {
        try lock.withLock {
            try note("removeEverything")
            if current == nil || isGone { throw CloudFailure.refused(0) }
            removeRows(of: current)
            isGone = true
            if losesAnswer { throw CloudFailure.unreachable }
        }
    }

    func signOut() async {
        lock.withLock {
            current = nil
            isGone = false
        }
    }

    private func note(_ call: String) throws {
        log.append(call)
        if let failure = failures.first(where: { call.hasPrefix($0.key) })?.value {
            throw failure
        }
    }

    private func removeRows(of person: UUID?) {
        guard let person else { return }
        for table in CloudTable.allCases {
            tables[table] = tables[table]?.filter { $0.value["user_id"] != .text(CloudRows.id(person)) }
        }
    }
}

/// The picture service, standing in: a bucket in memory, keyed the way the Worker keys it.
private nonisolated final class FakePhotos: CloudPhotos, @unchecked Sendable {
    private let lock = NSLock()
    private var files: [String: Data] = [:]
    private var log: [String] = []
    private var failures: [String: CloudFailure] = [:]
    private var hook: (@MainActor @Sendable (String) -> Void)?

    var keys: [String] { lock.withLock { files.keys.sorted() } }
    var calls: [String] { lock.withLock { log } }
    /// Called while a picture is on its way, with its name.
    var onSave: (@MainActor @Sendable (String) -> Void)? {
        get { lock.withLock { hook } }
        set { lock.withLock { hook = newValue } }
    }

    func file(_ key: String) -> Data? {
        lock.withLock { files[key] }
    }

    func forgetCalls() {
        lock.withLock { log = [] }
    }

    func fail(_ call: String, with failure: CloudFailure?) {
        lock.withLock { failures[call] = failure }
    }

    func save(_ picture: Data, as name: String, scan: UUID, token: String) async throws {
        try note("save \(name)")
        await onSave?(name)
        lock.withLock { files["\(Self.person(token))/\(CloudRows.id(scan))/\(name)"] = picture }
    }

    func removeScan(_ scan: UUID, token: String) async throws {
        try note("removeScan \(CloudRows.id(scan))")
        remove(under: "\(Self.person(token))/\(CloudRows.id(scan))/")
    }

    func removeEverything(token: String) async throws {
        try note("removeEverything")
        remove(under: "\(Self.person(token))/")
    }

    private func note(_ call: String) throws {
        try lock.withLock {
            log.append(call)
            if let failure = failures.first(where: { call.hasPrefix($0.key) })?.value {
                throw failure
            }
        }
    }

    private func remove(under prefix: String) {
        lock.withLock { files = files.filter { !$0.key.hasPrefix(prefix) } }
    }

    /// The fake backend's token names the person, as the real one does to the Worker.
    private static func person(_ token: String) -> String {
        String(token.dropFirst("token-".count))
    }
}
