import SwiftUI

/// A pause between questions: hair loss is common, and too gradual to judge by eye.
struct InsightStep: View {
    @State private var millions = 0
    @State private var showsSplit = false

    var body: some View {
        QuestionScaffold(
            eyebrow: "You’re not alone",
            title: "Hair loss is far more common than it feels."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                statCard
                mirrorCard
                Text("Source: MedlinePlus, U.S. National Library of Medicine.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .padding(.top, 2)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(320))
            for value in stride(from: 4, through: 80, by: 4) {
                if Task.isCancelled { return }
                withAnimation(.snappy(duration: 0.2)) {
                    millions = value
                }
                try? await Task.sleep(for: .milliseconds(34))
            }
            withAnimation(.smooth(duration: 0.8)) {
                showsSplit = true
            }
        }
    }

    private var statCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(millions)")
                        .font(.system(size: 60, weight: .semibold, design: .serif))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(millions)))
                    Text("million")
                        .font(.serif(.title2))
                }
                .foregroundStyle(Theme.ink)
                Text("Americans live with hereditary hair loss, the most common kind.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("About 80 million Americans live with hereditary hair loss, the most common kind.")

            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { geo in
                    let gap: CGFloat = 4
                    let total = geo.size.width - gap
                    HStack(spacing: gap) {
                        Capsule()
                            .fill(Theme.brand)
                            .frame(width: showsSplit ? total * 50 / 80 : 0)
                        Capsule()
                            .fill(Theme.gold)
                            .frame(width: showsSplit ? total * 30 / 80 : 0)
                    }
                }
                .frame(height: 8)
                .background(Theme.surfaceAlt, in: Capsule())

                HStack {
                    splitLabel("50M men", color: Theme.brand)
                    Spacer()
                    splitLabel("30M women", color: Theme.gold)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("About 50 million men and 30 million women.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20)
    }

    private var mirrorCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "eye.slash")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 38, height: 38)
                .background(Theme.selectedFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Too gradual for the mirror")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("Day to day, your hair looks the same. Recrown measures the change you can’t see, so you can act on it early.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func splitLabel(_ text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text)
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
        }
    }
}

#Preview {
    InsightStep()
        .background(Theme.bg)
}
