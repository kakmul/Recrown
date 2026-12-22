import SwiftUI

/// Primes the notification permission: the footer's primary button triggers the system prompt.
struct RemindersStep: View {
    let model: OnboardingModel
    @State private var appeared = false

    private var cadence: ScanCadence {
        model.profile.cadence ?? .monthly
    }

    var body: some View {
        QuestionScaffold(
            eyebrow: "Stay consistent",
            title: "Want a nudge when it’s time to scan?",
            subtitle: "Scans taken on a steady rhythm are the ones you can compare."
        ) {
            VStack(spacing: 30) {
                notificationPreview
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : -10)
                timeline
            }
        }
        .onAppear {
            withAnimation(.smooth(duration: 0.6).delay(0.35)) {
                appeared = true
            }
        }
    }

    private var notificationPreview: some View {
        HStack(alignment: .top, spacing: 12) {
            AppIconTile(size: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Recrown")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("now")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkTertiary)
                }
                Text("Time for your next scan")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("A quick scan today keeps your progress map up to date.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example reminder: Time for your next scan.")
    }

    /// The first scans on the chosen rhythm, starting from the baseline.
    private var timeline: some View {
        let labels = ["Baseline"] + cadence.milestones
        return VStack(alignment: .leading, spacing: 14) {
            Text("Your first scans")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
            HStack(alignment: .top, spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    VStack(spacing: 8) {
                        ZStack {
                            // Connectors to the neighbouring scans.
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(index == 0 ? Color.clear : Theme.stroke)
                                Rectangle()
                                    .fill(index == labels.count - 1 ? Color.clear : Theme.stroke)
                            }
                            .frame(height: 2)
                            Circle()
                                .fill(index == 0 ? Theme.brand : Theme.surface)
                                .overlay {
                                    Circle().strokeBorder(index == 0 ? Theme.brand : Theme.stroke, lineWidth: 2)
                                }
                                .frame(width: 16, height: 16)
                        }
                        Text(labels[index])
                            .font(.system(.caption, weight: index == 0 ? .semibold : .regular))
                            .foregroundStyle(index == 0 ? Theme.ink : Theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your first scans: \(ListFormatter.localizedString(byJoining: labels)).")
    }
}

#if DEBUG
#Preview {
    RemindersStep(model: OnboardingModel(step: .reminders, profile: .sample))
        .background(Theme.bg)
}
#endif
