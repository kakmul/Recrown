import SwiftUI

/// A second pause between questions, after the one about shedding: some shedding is
/// normal, and a trend says more than a day does.
struct PerspectiveStep: View {
    var body: some View {
        QuestionScaffold(
            eyebrow: "Worth knowing",
            title: "Some shedding is part of the cycle."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                rangeCard
                trendCard
                Text("Source: American Academy of Dermatology.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .padding(.top, 2)
            }
        }
    }

    private var rangeCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("50 – 100")
                .font(.system(size: 54, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.ink)
            Text("hairs a day is a normal amount to shed.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("50 to 100 hairs a day is a normal amount to shed.")
    }

    private var trendCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 38, height: 38)
                .background(Theme.selectedFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("The trend is what counts")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("One heavy week says little. Scans taken weeks apart show whether anything is really changing.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

#Preview {
    PerspectiveStep()
        .background(Theme.bg)
}
