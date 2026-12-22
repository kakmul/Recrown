import SwiftUI

/// The payoff: a summary of the plan built from the answers.
struct PlanStep: View {
    let model: OnboardingModel

    var body: some View {
        let profile = model.profile

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Your plan")
                Text(profile.firstName.isEmpty ? "Your plan is ready." : "\(profile.firstName), your plan is ready.")
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                Text("Here’s how Recrown will track your progress.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.top, 10)

                VStack(spacing: 12) {
                    focusCard(profile)

                    VStack(spacing: 0) {
                        PlanRow(
                            symbol: "calendar",
                            label: "Scan rhythm",
                            value: (profile.cadence ?? .monthly).title
                        )
                        divider
                        PlanRow(
                            symbol: "target",
                            label: "Your goal",
                            value: profile.goal?.title ?? "Monitor changes over time"
                        )
                        divider
                        PlanRow(
                            symbol: "pills",
                            label: "Tracked alongside",
                            value: profile.treatmentsSummary
                        )
                        divider
                        if let hair = profile.hairSummary {
                            PlanRow(symbol: "scissors", label: "Your hair at baseline", value: hair)
                            divider
                        }
                        if let span = profile.trackingSpan {
                            PlanRow(symbol: "hourglass", label: "Tracking for", value: span.title)
                            divider
                        }
                        PlanRow(
                            symbol: "bell",
                            label: "Reminders",
                            value: profile.remindersEnabled ? "On" : "Off"
                        )
                    }
                    .card(padding: 0)

                    baselineCard
                }
                .padding(.top, 26)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 28)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(height: 1)
            .padding(.leading, 64)
    }

    private func focusCard(_ profile: UserProfile) -> some View {
        HStack(spacing: 18) {
            ScalpMapView(
                selected: profile.focusZones,
                showsLabels: false,
                zoneFill: Theme.surfaceAlt,
                gapColor: Theme.surface
            )
            .frame(width: 92)
            VStack(alignment: .leading, spacing: 5) {
                Text("Focus zones")
                    .font(.system(.footnote, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(profile.focusZonesSummary)
                    .font(.serif(.title3))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(profile.tracksWholeScalp ? "Every zone measured evenly" : "Measured closely in every scan")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var baselineCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "viewfinder")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.gold)
                .frame(width: 38, height: 38)
                .background(Theme.gold.opacity(0.14), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("First up: your baseline scan")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("Your first scan becomes the reference every later scan is compared against.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct PlanRow: View {
    let symbol: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 32, height: 32)
                .background(Theme.selectedFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(.footnote, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(value)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    PlanStep(model: OnboardingModel(step: .plan, profile: .sample))
        .background(Theme.bg)
}
#endif
