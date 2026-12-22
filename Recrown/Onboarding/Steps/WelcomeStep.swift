import SwiftUI

struct WelcomeStep: View {
    @State private var appeared = false
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize: CGFloat = 46

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                LogoMark(color: Theme.gold)
                    .frame(width: 26, height: 26)
                Text("Recrown")
                    .font(.serif(.title3))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Recrown")

            // The body carries on behind the headline and melts into the stage there.
            HeadModelView(showsHint: true, bleed: 170)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    ExampleHeadTag()
                        .padding(.bottom, 4)
                }
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.94)

            VStack(alignment: .leading, spacing: 14) {
                Text("Take your\ncrown back.")
                    .font(.system(size: headlineSize, weight: .semibold, design: .serif))
                    .lineSpacing(-2)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Scan your hair, see your head in 3D, and compare your own photos month over month.")
                    .font(.body)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 20)
            .padding(.bottom, 12)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 14)
        }
        .onAppear {
            withAnimation(.smooth(duration: 0.9).delay(0.1)) {
                appeared = true
            }
        }
    }
}

#Preview {
    ZStack {
        ImmersiveBackdrop()
        WelcomeStep()
    }
    .environment(\.colorScheme, .dark)
}
