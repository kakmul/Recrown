import SwiftUI

/// The same head at two scans, side by side: thin on top as it was scanned, and filled in
/// the way a later scan could look. Turning or zooming either head moves both.
///
/// The second head is an illustration, not anyone's result, and the note above says so.
/// Once the person's own 3D model is there the two heads are theirs. The density map on
/// them is still the sample's, under the same note.
struct HeadComparisonView: View {
    /// Points below the frame the heads may spill into.
    var bleed: CGFloat = 0

    @State private var link = HeadTurnLink()

    var body: some View {
        HStack(spacing: 0) {
            scan(.thinning, title: "Month 1", color: Theme.gold)
            scan(.regrown, title: "Month 6", color: Theme.brand)
        }
        .overlay(alignment: .top) {
            Text("Illustration only, not a real result.")
                .font(.system(.caption2))
                .foregroundStyle(Theme.inkSecondary.opacity(0.85))
                .allowsHitTesting(false)
        }
    }

    private func scan(_ look: HeadLook, title: String, color: Color) -> some View {
        HeadModelView(look: look, bleed: bleed, link: link, file: HeadModelBuilder.shared.ownModel)
            .overlay(alignment: .bottom) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                    Text(title)
                }
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(Theme.ink)
                // The label sits on the chest, so it brings its own dark backing.
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.black.opacity(0.32), in: Capsule())
                .allowsHitTesting(false)
            }
    }
}

#if DEBUG
#Preview {
    HeadComparisonView(bleed: 60)
        .frame(height: 230)
        .padding(.bottom, 80)
        .background { ImmersiveBackdrop() }
}
#endif
