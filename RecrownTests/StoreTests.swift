import StoreKit
import StoreKitTest
import XCTest
@testable import Recrown

/// Runs the real `Store` against the local StoreKit environment described by `Recrown.storekit`.
@MainActor
final class StoreTests: XCTestCase {
    private var session: SKTestSession!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Recrown")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    override func tearDown() async throws {
        session.clearTransactions()
        session = nil
    }

    func testLoadsYearlyAndMonthlyPlans() async throws {
        let store = Store()
        await store.loadPlans()

        XCTAssertEqual(store.loadState, .ready)
        XCTAssertEqual(store.plans.map(\.id), [Store.yearlyID, Store.monthlyID])

        let yearly = try XCTUnwrap(store.plans.first)
        let monthly = try XCTUnwrap(store.plans.last)
        XCTAssertEqual(yearly.period, .year)
        XCTAssertEqual(yearly.price, Decimal(string: "39.99"))
        XCTAssertEqual(yearly.displayPrice, "$39.99")
        XCTAssertEqual(yearly.monthlyEquivalent, "$3.33")
        XCTAssertEqual(yearly.trial, PaywallPlan.Trial(count: 7, unit: .day))
        XCTAssertEqual(monthly.period, .month)
        XCTAssertEqual(monthly.displayPrice, "$9.99")
        XCTAssertNil(monthly.monthlyEquivalent)
        XCTAssertNil(monthly.trial)
        XCTAssertEqual(yearly.savingsPercent(comparedTo: monthly), 66)
        XCTAssertNil(monthly.savingsPercent(comparedTo: yearly))
    }

    func testStartsWithoutPlus() async throws {
        let store = Store()
        await store.refreshEntitlements()
        XCTAssertFalse(store.isPlus)
    }

    func testPurchaseUnlocksPlus() async throws {
        let store = Store()
        await store.loadPlans()
        let yearly = try XCTUnwrap(store.plans.first)

        let outcome = try await store.purchase(yearly)

        XCTAssertEqual(outcome, .purchased)
        XCTAssertTrue(store.isPlus)

        // A second store, as after relaunching the app, sees the same entitlement.
        let relaunched = Store()
        await relaunched.refreshEntitlements()
        XCTAssertTrue(relaunched.isPlus)
    }

    func testExpiryLocksPlusAndTrialIsNotOfferedTwice() async throws {
        let store = Store()
        await store.loadPlans()
        let yearly = try XCTUnwrap(store.plans.first)
        _ = try await store.purchase(yearly)
        XCTAssertTrue(store.isPlus)

        try session.expireSubscription(productIdentifier: Store.yearlyID)
        await store.refreshEntitlements()
        XCTAssertFalse(store.isPlus)

        await store.loadPlans()
        XCTAssertNil(store.plans.first?.trial, "The free trial was used, so it must not be advertised again.")
    }

    func testFailedPurchaseLeavesPlusLocked() async throws {
        session.failTransactionsEnabled = true
        let store = Store()
        await store.loadPlans()
        let monthly = try XCTUnwrap(store.plans.last)

        do {
            _ = try await store.purchase(monthly)
            XCTFail("The purchase was expected to fail.")
        } catch {
            XCTAssertFalse(store.isPlus)
        }
    }
}
