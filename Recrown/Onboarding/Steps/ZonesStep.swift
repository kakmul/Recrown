import SwiftUI

/// "Where do you notice it?" answered on a tappable top-down map of the scalp.
struct ZonesStep: View {
    let model: OnboardingModel

    var body: some View {
        QuestionScaffold(
            eyebrow: "Your scalp",
            title: "Where do you notice it most?",
            subtitle: "Tap every area that applies. These become the focus zones of your scans."
        ) {
            VStack(spacing: 22) {
                VStack(spacing: 8) {
                    orientationLabel("Front")
                    ScalpMapView(selected: model.profile.zones) { zone in
                        model.toggle(zone)
                    }
                    .frame(maxWidth: 270)
                    orientationLabel("Back")
                }
                .frame(maxWidth: .infinity)

                OptionRow(
                    title: "I’m not sure",
                    subtitle: "Track my whole scalp evenly",
                    isSelected: model.profile.zonesUnsure,
                    style: .multiple
                ) {
                    model.toggleZonesUnsure()
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.profile.zones)
        .sensoryFeedback(.selection, trigger: model.profile.zonesUnsure)
    }

    private func orientationLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Theme.inkTertiary)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    ZonesStep(model: OnboardingModel(step: .zones, profile: .sample))
        .background(Theme.bg)
}
#endif
