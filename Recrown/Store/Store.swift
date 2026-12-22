import Observation
import StoreKit
import SwiftUI

// MARK: - Plans

/// One subscription option, in the shape the paywall shows it.
/// Everything here comes from the App Store product, so no price is ever written in code.
nonisolated struct PaywallPlan: Identifiable, Equatable, Sendable {
    enum Period: Equatable, Sendable {
        case month, year

        /// "per year"
        var perLabel: String {
            switch self {
            case .month: "per month"
            case .year: "per year"
            }
        }

        var title: String {
            switch self {
            case .month: "Monthly"
            case .year: "Yearly"
            }
        }
    }

    /// The length of a free trial.
    struct Trial: Equatable, Sendable {
        enum Unit: Equatable, Sendable {
            case day, month, year
        }

        let count: Int
        let unit: Unit

        /// "7 days", "1 month"
        var length: String {
            let noun = switch unit {
            case .day: "day"
            case .month: "month"
            case .year: "year"
            }
            return count == 1 ? "1 \(noun)" : "\(count) \(noun)s"
        }
    }

    /// The App Store product identifier.
    let id: String
    let period: Period
    /// What one period costs, formatted for the storefront: "$39.99".
    let displayPrice: String
    let price: Decimal
    /// A yearly price spread over twelve months, formatted: "$3.33". Nil for monthly plans.
    let monthlyEquivalent: String?
    /// The free trial this person can still claim, if any.
    let trial: Trial?

    /// How much cheaper a year of this plan is than a year of `other`, in whole percent.
    func savingsPercent(comparedTo other: PaywallPlan) -> Int? {
        guard period == .year, other.period == .month, other.price > 0 else { return nil }
        let fraction = 1 - price / (other.price * 12)
        let percent = Int((NSDecimalNumber(decimal: fraction).doubleValue * 100).rounded(.down))
        return percent > 0 ? percent : nil
    }
}

// MARK: - Store

nonisolated enum StoreError: LocalizedError {
    case unknownPlan
    case unverified

    var errorDescription: String? {
        switch self {
        case .unknownPlan: "That plan isn’t available right now."
        case .unverified: "The App Store couldn’t verify this purchase."
        }
    }
}

/// Recrown Plus: loads the plans, buys and restores them, and knows whether Plus is active.
@Observable
final class Store {
    enum LoadState: Equatable {
        case loading, ready, unavailable
    }

    enum PurchaseOutcome: Equatable {
        case purchased
        case cancelled
        /// Waiting on something outside the app, such as Ask to Buy approval.
        case pending
    }

    static let yearlyID = "com.recrown.app.plus.yearly"
    static let monthlyID = "com.recrown.app.plus.monthly"
    static let productIDs = [yearlyID, monthlyID]

    /// Yearly first.
    private(set) var plans: [PaywallPlan] = []
    private(set) var loadState: LoadState = .loading
    private(set) var isPlus = false
    /// True once the App Store has been asked whether Plus is active. Until then `isPlus`
    /// being false says nothing yet.
    private(set) var hasCheckedPlus = false

    @ObservationIgnored private var products: [String: Product] = [:]
    @ObservationIgnored private var updates: Task<Void, Never>?
    private let mock: MockBehavior?

    init() {
        mock = nil
    }

    /// Starts listening for transactions made outside the paywall (renewals, refunds,
    /// purchases approved later), then brings entitlements and plans up to date.
    func start() async {
        if mock == nil {
            if updates == nil {
                updates = Task { [weak self] in
                    for await update in Transaction.updates {
                        if case .verified(let transaction) = update {
                            await transaction.finish()
                        }
                        await self?.refreshEntitlements()
                    }
                }
            }
            await refreshEntitlements()
        }
        hasCheckedPlus = true
        await loadPlans()
    }

    func loadPlans() async {
        if let mock {
            await loadMockPlans(mock)
            return
        }
        if plans.isEmpty {
            loadState = .loading
        }
        let loaded = (try? await Product.products(for: Self.productIDs)) ?? []
        var byID: [String: Product] = [:]
        var built: [PaywallPlan] = []
        for id in Self.productIDs {
            guard let product = loaded.first(where: { $0.id == id }),
                  let plan = await Self.plan(for: product) else { continue }
            byID[id] = product
            built.append(plan)
        }
        products = byID
        plans = built
        loadState = built.isEmpty ? .unavailable : .ready
    }

    /// Buys a plan. Pass the view's `purchase` environment action so the payment sheet
    /// is shown in the right scene.
    func purchase(_ plan: PaywallPlan, using action: PurchaseAction? = nil) async throws -> PurchaseOutcome {
        if mock != nil {
            try? await Task.sleep(for: .milliseconds(900))
            isPlus = true
            return .purchased
        }
        guard let product = products[plan.id] else { throw StoreError.unknownPlan }
        let result: Product.PurchaseResult
        if let action {
            result = try await action(product)
        } else {
            result = try await product.purchase()
        }
        switch result {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw StoreError.unverified }
            await transaction.finish()
            await refreshEntitlements()
            return .purchased
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    /// Re-syncs with the App Store. Returns whether Plus is active afterwards.
    func restore() async throws -> Bool {
        if mock != nil {
            try? await Task.sleep(for: .milliseconds(700))
            return isPlus
        }
        try await AppStore.sync()
        await refreshEntitlements()
        return isPlus
    }

    func refreshEntitlements() async {
        guard mock == nil else { return }
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement else { continue }
            if Self.productIDs.contains(transaction.productID), transaction.revocationDate == nil {
                active = true
            }
        }
        isPlus = active
    }

    // MARK: - Product mapping

    private static func plan(for product: Product) async -> PaywallPlan? {
        guard let subscription = product.subscription else { return nil }
        let unit = subscription.subscriptionPeriod.unit
        let count = subscription.subscriptionPeriod.value
        let period: PaywallPlan.Period
        if unit == .year && count == 1 {
            period = .year
        } else if unit == .month && count == 1 {
            period = .month
        } else {
            return nil
        }

        var trial: PaywallPlan.Trial?
        if let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial,
           await subscription.isEligibleForIntroOffer {
            trial = Self.trial(for: offer)
        }

        return PaywallPlan(
            id: product.id,
            period: period,
            displayPrice: product.displayPrice,
            price: product.price,
            monthlyEquivalent: period == .year ? (product.price / 12).formatted(product.priceFormatStyle) : nil,
            trial: trial
        )
    }

    private static func trial(for offer: Product.SubscriptionOffer) -> PaywallPlan.Trial? {
        let count = offer.period.value * max(offer.periodCount, 1)
        switch offer.period.unit {
        case .day: return .init(count: count, unit: .day)
        case .week: return .init(count: count * 7, unit: .day)
        case .month: return .init(count: count, unit: .month)
        case .year: return .init(count: count, unit: .year)
        @unknown default: return nil
        }
    }

    // MARK: - Mock (development only)

    /// How a mocked store behaves. A mocked store never talks to the App Store, so the
    /// paywall can be looked at where no StoreKit configuration is attached.
    enum MockBehavior: String {
        case ready, noTrial, loading, unavailable
        /// Plans loaded and Recrown Plus already active, for looking at the app as a
        /// subscriber sees it.
        case plus
    }

    #if DEBUG
    init(mock: MockBehavior) {
        self.mock = mock
        switch mock {
        case .ready:
            plans = PaywallPlan.samples(trial: true)
            loadState = .ready
        case .noTrial:
            plans = PaywallPlan.samples(trial: false)
            loadState = .ready
        case .plus:
            plans = PaywallPlan.samples(trial: false)
            loadState = .ready
            isPlus = true
        case .loading:
            loadState = .loading
        case .unavailable:
            loadState = .unavailable
        }
    }
    #endif

    private func loadMockPlans(_ mock: MockBehavior) async {
        // Only the failing store has anything to redo: it "tries" again and fails again.
        guard mock == .unavailable else { return }
        loadState = .loading
        try? await Task.sleep(for: .milliseconds(700))
        loadState = .unavailable
    }
}

#if DEBUG
extension PaywallPlan {
    /// Stand-in plans for previews and the mocked store; they mirror `Recrown.storekit`.
    static func samples(trial: Bool) -> [PaywallPlan] {
        [
            PaywallPlan(
                id: Store.yearlyID,
                period: .year,
                displayPrice: "$39.99",
                price: Decimal(string: "39.99")!,
                monthlyEquivalent: "$3.33",
                trial: trial ? Trial(count: 7, unit: .day) : nil
            ),
            PaywallPlan(
                id: Store.monthlyID,
                period: .month,
                displayPrice: "$9.99",
                price: Decimal(string: "9.99")!,
                monthlyEquivalent: nil,
                trial: nil
            ),
        ]
    }
}
#endif
