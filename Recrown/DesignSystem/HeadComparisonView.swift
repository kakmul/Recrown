import SwiftUI

/// A head at two scans, side by side: as it is, and with fuller hair, the way a later scan
/// could look. It is the person's own once both of their portraits are drawn, and the example
/// head until then; the two are never mixed. The second one is an illustration, not anyone's
/// result, and the note above says so.
struct HeadComparisonView: View {
    /// The person's portraits, if there are any.
    var portraits = PortraitStudio.Pictures()
    /// Points below the frame the heads may spill into.
    var bleed: CGFloat = 0

    var body: some View {
        ZStack {
            if let clear = portraits.clear, let fuller = portraits.fuller {
                HStack(spacing: 0) {
                    PortraitPicture(cutout: clear, bleed: bleed)
                        .overlay(alignment: .bottom) { tag("Month 1", color: Theme.gold) }
                    PortraitPicture(cutout: fuller, bleed: bleed, label: "Illustration of you with fuller hair, drawn by AI")
                        .overlay(alignment: .bottom) { tag("Month 6", color: Theme.brand) }
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 0) {
                    HeadPicture(look: .thinning, bleed: bleed)
                        .overlay(alignment: .bottom) { tag("Month 1", color: Theme.gold) }
                    HeadPicture(look: .fuller, bleed: bleed)
                        .overlay(alignment: .bottom) { tag("Month 6", color: Theme.brand) }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: portraits)
        .overlay(alignment: .top) {
            Text("Illustration only, not a real result.")
                .font(.system(.caption2))
                .foregroundStyle(Theme.inkSecondary.opacity(0.85))
                .allowsHitTesting(false)
        }
    }

    private func tag(_ title: String, color: Color) -> some View {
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

#if DEBUG
#Preview {
    HeadComparisonView(bleed: 60)
        .frame(height: 230)
        .padding(.bottom, 80)
        .background { ImmersiveBackdrop() }
}
#endif
