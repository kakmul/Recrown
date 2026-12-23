import SwiftUI

/// Explains the core feature before asking how often to use it.
///
/// By now the baseline scan may already have been taken: the photos on show are then the
/// person's own, and an example picture stands in otherwise.
struct ScanExplainerStep: View {
    /// The baseline scan, when it was taken earlier in the onboarding.
    var scan: Scan?
    var store = ScanStore.shared

    /// The view that is shown large, once one of the small ones was tapped: the scan's cover
    /// until then.
    @State private var angle: ScanAngle?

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
            title: "Recrown checks each photo",
            detail: "Light and focus, on your iPhone, so you know what’s worth retaking."
        ),
        Stage(
            id: 3,
            title: "Compare scans over time",
            detail: "Drag between your own photos and judge the change for yourself."
        ),
    ] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                picture
                    .frame(maxWidth: .infinity)

                Eyebrow("How it works")
                    .padding(.top, 22)
                Text("Your head, from five angles.")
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

                Text("Recrown keeps a photo record. It doesn’t measure hair density, and it doesn’t diagnose or treat any condition.")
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
    }

    @ViewBuilder
    private var picture: some View {
        if let scan {
            let shown = angle ?? scan.cover
            VStack(spacing: 14) {
                // Tall enough for the head to fill the stage, so the hair can be seen well.
                // It can be pinched larger; the top of the stage lies under the header.
                PortraitStage(scan: scan, angle: shown, store: store, bleed: 50, isScanning: true)
                    .frame(height: 420)
                    .stageZoom(bleed: 50, top: 24, resetOn: shown)
                PortraitNote(scan: scan, store: store)
                PortraitStrip(
                    scan: scan,
                    store: store,
                    spacing: 8,
                    cornerRadius: 10,
                    selection: Binding { shown } set: { angle = $0 }
                )
                .frame(height: 72)
            }
            // The stage keeps some room above the hair, which the header already gives.
            .padding(.top, -28)
            .sensoryFeedback(.selection, trigger: angle)
        } else {
            HeadPicture(look: .turned, bleed: 110)
                .frame(height: 300)
                .overlay(alignment: .bottom) {
                    StageTag.example
                }
        }
    }
}

#Preview {
    ZStack {
        ImmersiveBackdrop()
        ScanExplainerStep()
    }
    .environment(\.colorScheme, .dark)
}
