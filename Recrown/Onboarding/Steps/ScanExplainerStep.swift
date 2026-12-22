import SwiftUI

/// Explains the core feature before asking how often to use it.
///
/// By now the baseline scan may already have been taken, and its 3D model may be ready: the
/// head on show is then the person's own, and the sample head otherwise. Nothing is said
/// about a model that is still being built: the sample head stands in until it is there.
struct ScanExplainerStep: View {
    /// The baseline scan, when it was taken earlier in the onboarding.
    var scan: Scan?
    var builder = HeadModelBuilder.shared

    /// True once the head on show is the person's own.
    @State private var showsOwn = false

    private struct Stage: Identifiable {
        let id: Int
        let title: String
        let detail: String
    }

    private var stages: [Stage] { [
        Stage(
            id: 1,
            title: scan == nil ? "Take five guided photos" : "Your five photos are in",
            detail: "Front, both sides, top and back."
        ),
        Stage(
            id: 2,
            title: "Recrown builds your 3D scalp map",
            detail: "Every zone is measured the same way, every time."
        ),
        Stage(
            id: 3,
            title: "Compare scans over time",
            detail: "See where density is holding, improving or slipping."
        ),
    ] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HeadModelView(showsHint: true, bleed: 110, file: builder.ownModel) { isOwn in
                    showsOwn = isOwn
                }
                .frame(height: 300)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) {
                    if showsOwn {
                        ownTag
                    } else {
                        // The density map is drawn on the sample head only.
                        DensityLegend()
                    }
                }

                Eyebrow("How it works")
                    .padding(.top, 22)
                Text("Your scalp, mapped in 3D.")
                    .font(.serif(.title))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 20) {
                    ForEach(stages) { stage in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(stage.id)")
                                .font(.serif(.subheadline))
                                .foregroundStyle(Theme.gold)
                                .frame(width: 30, height: 30)
                                .overlay {
                                    Circle().strokeBorder(Theme.gold.opacity(0.55), lineWidth: 1)
                                }
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(stage.title)
                                    .font(.system(.body, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(stage.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 24)

                Text("Recrown tracks changes over time. It doesn’t diagnose or treat any condition.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 26)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .animation(.smooth(duration: 0.3), value: showsOwn)
    }

    private var ownTag: some View {
        Label(
            builder.isSample ? "Sample model for testing" : "Your 3D model",
            systemImage: "person.crop.circle.badge.checkmark"
        )
        .font(.system(.caption, weight: .medium))
        .foregroundStyle(Theme.inkSecondary)
        // It sits on top of the chest, so it brings its own dark backing.
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.black.opacity(0.32), in: Capsule())
    }
}

#Preview {
    ZStack {
        ImmersiveBackdrop()
        ScanExplainerStep()
    }
    .environment(\.colorScheme, .dark)
}
