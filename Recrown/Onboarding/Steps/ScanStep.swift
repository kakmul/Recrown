import SwiftUI

/// Asks for the baseline scan straight after the name, so that its 3D model can be built
/// while the rest of the questions are answered. The footer opens the scanner or puts the
/// scan off; Home offers it again to someone who put it off.
struct ScanStep: View {
    var body: some View {
        ScrollView {
            ScanIntroContent(detail: detail)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var detail: String? {
        HeadModelBuilder.shared.isAvailable
            ? "Front, both sides, top and back. Your 3D model is built from them while you answer the next few questions."
            : nil
    }
}

#Preview {
    ZStack {
        ImmersiveBackdrop()
        ScanStep()
    }
    .environment(\.colorScheme, .dark)
}
