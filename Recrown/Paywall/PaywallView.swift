import StoreKit
import SwiftUI

/// Where the legal pages live.
enum AppLinks {
    /// Apple's standard license agreement, which applies until Recrown has its own terms.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// The privacy policy, served by the site in `web/`. Apple requires it to open from inside
    /// the app; change it here if the site moves to a domain of its own.
    static let privacy = URL(string: "https://recrown-five.vercel.app/privacy")
}

/// The Recrown Plus offer: shown once after onboarding, and again from Home.
struct PaywallView: View {
    enum Entry {
        /// Right after the plan was built.
        case afterOnboarding
        /// Opened later, from inside the app.
        case upgrade
    }

    var profile: UserProfile?
    var entry: Entry = .upgrade
    /// The person's first scan, whose portraits the comparison shows once they are drawn.
    var scan: Scan?
    var scans = ScanStore.shared
    /// Called when the paywall should go away, whether or not anything was bought.
    var onClose: () -> Void

    @Environment(Store.self) private var store
    @Environment(\.purchase) private var purchaseAction
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var selectedID = Store.yearlyID
    @State private var activity: Activity?
    @State private var notice: Notice?
    @State private var welcome: String?
    @State private var appeared = false

    private enum Activity {
        case purchasing, restoring
    }

    private struct Notice {
        let title: String
        let message: String
    }

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            if let welcome {
                PaywallWelcome(message: welcome)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                offer
                    .transition(.opacity)
            }
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: selectedID)
        .sensoryFeedback(.success, trigger: welcome != nil) { _, isWelcoming in isWelcoming }
        .alert(
            notice?.title ?? "",
            isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } }),
            presenting: notice
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { notice in
            Text(notice.message)
        }
        .onAppear {
            appeared = true
        }
        .task {
            // Brings the portraits back after a launch. It never asks here: the offer is no
            // place for another question.
            if let scan {
                PortraitStudio.shared.prepare(scan, in: scans)
            }
        }
        .task {
            if store.loadState == .unavailable {
                await store.loadPlans()
            }
        }
        // The status bar turns light once the paywall has finished arriving.
        .darkWindow()
    }

    // MARK: - Layout

    private var offer: some View {
        // At accessibility text sizes the purchase panel is too tall to stay pinned,
        // so it scrolls with the rest instead.
        let pinsPanel = !typeSize.isAccessibilitySize
        return GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    HeadComparisonView(portraits: PortraitStudio.shared.pictures(of: scan), bleed: 90)
                        .frame(height: min(max(geo.size.height * 0.26, 130), 230))
                        .frame(maxWidth: .infinity)
                        .reveal(appeared, delay: 0)

                    pitch
                        .padding(.horizontal, Theme.screenPadding)
                        .padding(.top, 6)

                    if !pinsPanel {
                        purchasePanel
                            .padding(.top, 12)
                    }
                }
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                topBar
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if pinsPanel {
                    purchasePanel
                        .background {
                            // Lets the pitch dissolve behind the plans instead of being cut off.
                            LinearGradient(
                                stops: [
                                    .init(color: Theme.stage.opacity(0), location: 0),
                                    .init(color: Theme.stage, location: 0.12),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .ignoresSafeArea(edges: .bottom)
                        }
                }
            }
        }
    }

    private var topBar: some View {
        ZStack {
            HStack(spacing: 8) {
                LogoMark(color: Theme.gold)
                    .frame(width: 20, height: 20)
                Text("Recrown Plus")
                    .font(.serif(.headline))
                    .foregroundStyle(Theme.ink)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Recrown Plus")
            .accessibilityAddTraits(.isHeader)

            HStack {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 32, height: 32)
                        .background(Theme.ink.opacity(0.09), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close")
                .disabled(activity != nil)
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .reveal(appeared, delay: 0)
    }

    private var pitch: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(eyebrow)
                .reveal(appeared, delay: 0.08)
            Text("See what the mirror can’t.")
                .font(.serif(.largeTitle))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
                .reveal(appeared, delay: 0.08)

            VStack(alignment: .leading, spacing: 15) {
                ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                    FeatureRow(feature: feature)
                        .reveal(appeared, delay: 0.16 + Double(index) * 0.06)
                }
            }
            .padding(.top, 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var purchasePanel: some View {
        VStack(spacing: 0) {
            planPicker

            Button(action: primaryTapped) {
                ZStack {
                    Text(primaryTitle)
                        .opacity(activity == .purchasing ? 0 : 1)
                    if activity == .purchasing {
                        ProgressView()
                            .tint(Theme.onBrand)
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(store.loadState == .loading || activity != nil)
            .padding(.top, 14)

            Text(disclosure)
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .animation(.smooth(duration: 0.2), value: selectedID)

            footerLinks
                .padding(.top, 2)
        }
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, 26)
        .padding(.bottom, 2)
        .reveal(appeared, delay: 0.3)
    }

    @ViewBuilder
    private var planPicker: some View {
        switch store.loadState {
        case .ready:
            VStack(spacing: 10) {
                ForEach(store.plans) { plan in
                    PlanRow(
                        plan: plan,
                        badge: badge(for: plan),
                        isSelected: plan.id == selectedPlan?.id
                    ) {
                        selectedID = plan.id
                    }
                }
            }
        case .loading:
            VStack(spacing: 10) {
                PlanPlaceholder()
                PlanPlaceholder()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading plans")
        case .unavailable:
            VStack(spacing: 6) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                Text("Plans couldn’t be loaded")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)
                Text("Check your connection, then try again.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 142)
            .background(Theme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var footerLinks: some View {
        HStack(spacing: 10) {
            Button(action: restore) {
                Text(activity == .restoring ? "Restoring…" : "Restore purchases")
            }
            .disabled(activity != nil)
            Text("·").accessibilityHidden(true)
            Link("Terms", destination: AppLinks.terms)
            if let privacy = AppLinks.privacy {
                Text("·").accessibilityHidden(true)
                Link("Privacy", destination: privacy)
            }
        }
        .font(.system(.caption, weight: .medium))
        .foregroundStyle(Theme.inkTertiary)
        .tint(Theme.inkTertiary)
        .frame(minHeight: 40)
    }

    // MARK: - Copy

    private var eyebrow: String {
        let name = profile?.firstName ?? ""
        switch entry {
        case .afterOnboarding:
            return name.isEmpty ? "Your plan is ready" : "Your plan is ready, \(name)"
        case .upgrade:
            return name.isEmpty ? "Built around your plan" : "Built around your plan, \(name)"
        }
    }

    /// What Plus opens, and nothing it doesn't: scans follow the schedule, and Recrown
    /// measures no density, so neither unlimited scans nor trends may be promised here.
    /// Each detail fits one line, or the third feature slips behind the plans.
    private var features: [Feature] {
        let rhythm: String = switch profile?.cadence ?? .monthly {
        case .biweekly: "every two weeks"
        case .monthly: "every month"
        case .quarterly: "every three months"
        }
        let zones: String
        if let profile, !profile.tracksWholeScalp {
            let names = ScalpZone.allCases.filter { profile.zones.contains($0) }.map { $0.title.lowercased() }
            zones = "your " + ListFormatter.localizedString(byJoining: names)
        } else {
            zones = "your whole scalp"
        }
        return [
            Feature(
                icon: "camera.viewfinder",
                title: "A new scan \(rhythm)",
                detail: "Five guided photos, on the day it’s due."
            ),
            Feature(
                icon: "square.split.2x1",
                title: "Any two scans, side by side",
                detail: "Judge \(zones) for yourself."
            ),
            Feature(
                icon: "calendar",
                title: "Routine log and hair calendar",
                detail: "Tick off each day and see your streak."
            ),
        ]
    }

    private var selectedPlan: PaywallPlan? {
        store.plans.first { $0.id == selectedID } ?? store.plans.first
    }

    private func badge(for plan: PaywallPlan) -> String? {
        guard let monthly = store.plans.first(where: { $0.period == .month }),
              let percent = plan.savingsPercent(comparedTo: monthly) else { return nil }
        return "Save \(percent)%"
    }

    private var primaryTitle: String {
        switch store.loadState {
        case .unavailable:
            "Try again"
        case .loading, .ready:
            if let trial = selectedPlan?.trial {
                "Try \(trial.length) free"
            } else {
                "Continue"
            }
        }
    }

    /// What will be charged and when, in full, right under the button.
    private var disclosure: String {
        guard store.loadState == .ready, let plan = selectedPlan else {
            return "Prices are shown before anything is charged."
        }
        let price = "\(plan.displayPrice) \(plan.period.perLabel)"
        if let trial = plan.trial {
            return "\(trial.length) free, then \(price). Renews automatically. Cancel anytime."
        }
        return "\(price). Renews automatically. Cancel anytime."
    }

    // MARK: - Actions

    private func primaryTapped() {
        guard activity == nil else { return }
        guard store.loadState == .ready, let plan = selectedPlan else {
            Task { await store.loadPlans() }
            return
        }
        activity = .purchasing
        Task {
            defer { activity = nil }
            do {
                switch try await store.purchase(plan, using: purchaseAction) {
                case .purchased:
                    celebrate(plan.trial.map { "Your \($0.length) of Recrown Plus start now." }
                        ?? "Recrown Plus is active.")
                case .pending:
                    notice = Notice(
                        title: "Waiting for approval",
                        message: "Recrown Plus will unlock as soon as this purchase is approved."
                    )
                case .cancelled:
                    break
                }
            } catch {
                notice = Notice(title: "Purchase didn’t go through", message: error.localizedDescription)
            }
        }
    }

    private func restore() {
        guard activity == nil else { return }
        activity = .restoring
        Task {
            defer { activity = nil }
            do {
                if try await store.restore() {
                    celebrate("Recrown Plus is active again.")
                } else {
                    notice = Notice(
                        title: "Nothing to restore",
                        message: "We couldn’t find a Recrown Plus subscription for this Apple Account."
                    )
                }
            } catch {
                notice = Notice(title: "Restore didn’t go through", message: error.localizedDescription)
            }
        }
    }

    private func celebrate(_ message: String) {
        withAnimation(.smooth(duration: 0.45)) {
            welcome = message
        }
        Task {
            try? await Task.sleep(for: .milliseconds(2000))
            close()
        }
    }

    private func close() {
        WindowAppearance.setDark(false)
        onClose()
    }
}

// MARK: - Pieces

private struct Feature {
    let icon: String
    let title: String
    let detail: String
}

private struct FeatureRow: View {
    let feature: Feature

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: feature.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.gold)
                .frame(width: 38, height: 38)
                .background(Theme.gold.opacity(0.13), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(feature.detail)
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PlanRow: View {
    let plan: PaywallPlan
    let badge: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Button(action: action) {
            HStack(spacing: 14) {
                SelectionIndicator(isSelected: isSelected)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(plan.period.title)
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        if let badge {
                            Text(badge.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(Theme.onBrand)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Theme.gold, in: Capsule())
                        }
                    }
                    Text(caption)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // The amount actually billed is the most prominent price on the row.
                VStack(alignment: .trailing, spacing: 1) {
                    Text(plan.displayPrice)
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(plan.period.perLabel)
                        .font(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 66)
            .background(isSelected ? Theme.selectedFill : Theme.surface.opacity(0.7), in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Theme.brand : Theme.stroke, lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(PressScaleStyle())
        .animation(.snappy(duration: 0.22), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var caption: String {
        var parts: [String] = []
        if let trial = plan.trial {
            parts.append("\(trial.length) free")
        }
        if let monthly = plan.monthlyEquivalent {
            parts.append("\(monthly) a month")
        }
        return parts.isEmpty ? "Flexible, cancel anytime" : parts.joined(separator: " · ")
    }

    private var accessibilityLabel: String {
        var parts = [plan.period.title, "\(plan.displayPrice) \(plan.period.perLabel)", caption]
        if let badge {
            parts.append(badge)
        }
        return parts.joined(separator: ", ")
    }
}

/// Stands in for a plan row while prices load.
private struct PlanPlaceholder: View {
    @State private var dimmed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Theme.surface.opacity(0.7))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .frame(height: 66)
            .opacity(dimmed ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    dimmed = true
                }
            }
    }
}

/// The moment after a purchase, before the paywall hands over to the app.
private struct PaywallWelcome: View {
    let message: String
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            LogoMark(color: Theme.gold)
                .frame(width: 88, height: 88)
                .scaleEffect(shown ? 1 : 0.6)
                .opacity(shown ? 1 : 0)
            Text("You’re in.")
                .font(.serif(.largeTitle))
                .foregroundStyle(Theme.ink)
                .padding(.top, 28)
            Text(message)
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
        }
        .padding(.horizontal, 40)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.3)) {
                shown = true
            }
        }
    }
}

#if DEBUG
#Preview("Paywall") {
    PaywallView(profile: .sample, entry: .afterOnboarding, onClose: {})
        .environment(Store(mock: .ready))
}
#endif
