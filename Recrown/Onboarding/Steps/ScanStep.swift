import SwiftUI

/// Asks for the baseline scan straight after the name. The footer opens the scanner or puts
/// the scan off; Home offers it again to someone who put it off.
struct ScanStep: View {
    var body: some View {
        ScrollView {
            ScanIntroContent(hasAgreement: PortraitStudio.shared.isAvailable)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }
}

#Preview {
    ZStack {
        ImmersiveBackdrop()
        ScanStep()
    }
    .environment(\.colorScheme, .dark)
}
