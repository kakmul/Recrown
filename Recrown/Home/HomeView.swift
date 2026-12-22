import StoreKit
import SwiftUI

/// Where the onboarding lands: the plan and the baseline scan, taken or still to take.
struct HomeView: View {
    let profile: UserProfile
    var onRestartOnboarding: () -> Void

    @Environment(Store.self) private var store
    @State private var showsPaywall = false
    @State private var showsManageSubscription = false
    @State private var showsScan = false
    /// The first scan, if it has been taken.
    @State private var baseline = ScanStore.shared.baseline

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 9) {
                    LogoMark(color: Theme.gold)
                        .frame(width: 24, height: 24)
                    Text("Recrown")
                        .font(.serif(.headline))
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Recrown")

                Text(profile.firstName.isEmpty ? "Welcome." : "Welcome, \(profile.firstName).")
                    .font(.serif(.largeTitle))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 22)
                    .accessibilityAddTraits(.isHeader)
                Text(baseline == nil
                    ? "Your plan is set. Everything starts with a baseline."
                    : "Your baseline is set. Later scans are compared against it.")
                    .font(.callout)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.top, 8)

                Group {
                    if let baseline {
                        baselineCard(for: baseline)
                    } else {
                        firstScanCard
                    }
                }
                .padding(.top, 24)

                HStack(spacing: 12) {
                    summaryTile(label: "Focus zones", value: profile.focusZonesSummary)
                    summaryTile(label: "Scan rhythm", value: (profile.cadence ?? .monthly).title)
                }
                .padding(.top, 12)

                plusCard
                    .padding(.top, 12)

                #if DEBUG
                Button("Restart onboarding", action: onRestartOnboarding)
                    .buttonStyle(QuietButtonStyle())
                    .padding(.top, 20)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallView(profile: profile, entry: .upgrade) {
                showsPaywall = false
            }
        }
        .fullScreenCover(isPresented: $showsScan) {
            ScanJourney(profile: profile, doneTitle: "Done") { _ in
                // Home is about to show again; it gets its own appearance back before the cover leaves.
                WindowAppearance.setDark(false)
                baseline = ScanStore.shared.baseline
                showsScan = false
            }
        }
        .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
    }

    /// Recrown Plus: the way in for people who haven't subscribed, the status for those who have.
    private var plusCard: some View {
        Button {
            if store.isPlus {
                showsManageSubscription = true
            } else {
                showsPaywall = true
            }
        } label: {
            HStack(spacing: 14) {
                LogoMark(color: Theme.gold)
                    .frame(width: 24, height: 24)
                    .frame(width: 44, height: 44)
                    .background(Theme.gold.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recrown Plus")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(store.isPlus ? "Active. Tap to manage your subscription." : "Unlimited scans, comparisons and trends")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: store.isPlus ? "checkmark.seal.fill" : "chevron.right")
                    .font(.system(size: store.isPlus ? 20 : 14, weight: .semibold))
                    .foregroundStyle(store.isPlus ? Theme.brand : Theme.inkTertiary)
            }
            .card(padding: 16)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// The invitation to take the baseline scan, for someone who put it off.
    private var firstScanCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeadModelView(bleed: 90)
                .frame(height: 230)
                .frame(maxWidth: .infinity)

            Eyebrow("First up")
            Text("Your baseline scan")
                .font(.serif(.title2))
                .foregroundStyle(Theme.ink)
                .padding(.top, 8)
            Text("Five guided photos set the reference every later scan is compared against.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Button("Start baseline scan") {
                showsScan = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 18)
        }
        .stageCard()
    }

    private func baselineCard(for scan: Scan) -> some View {
        let cadence = profile.cadence ?? .monthly
        let due = cadence.nextScan(after: scan.date).formatted(date: .abbreviated, time: .omitted)
        return VStack(alignment: .leading, spacing: 0) {
            ScanModelCard(scan: scan)
                .padding(.bottom, 12)
            ScanStrip(scan: scan)

            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Baseline")
                    .padding(.top, 18)
                Text("Captured \(scan.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.serif(.title2))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 8)
                Text("Your next scan is due \(due).")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            .accessibilityElement(children: .combine)
        }
        .stageCard()
    }

    private func summaryTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
            Text(value)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
        .card(padding: 16)
        .accessibilityElement(children: .combine)
    }
}

/// The photos of a scan, side by side.
private struct ScanStrip: View {
    let scan: Scan

    @State private var images: [ScanAngle: UIImage] = [:]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(scan.photos, id: \.angle) { photo in
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                Theme.surface
                    .aspectRatio(0.75, contentMode: .fit)
                    .overlay {
                        if let image = images[photo.angle] {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        }
                    }
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(Theme.stroke, lineWidth: 1)
                    }
                    .accessibilityLabel("\(photo.angle.title) view")
            }
        }
        .task(id: scan.id) {
            let scan = scan
            images = await Task.detached(priority: .userInitiated) {
                var images: [ScanAngle: UIImage] = [:]
                for photo in scan.photos {
                    images[photo.angle] = ScanStore.shared.image(photo.angle, in: scan, maxPixel: 360)
                }
                return images
            }.value
        }
    }
}

private extension View {
    /// The dark evergreen card the baseline scan sits on.
    func stageCard() -> some View {
        self
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ImmersiveBackdrop()
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .environment(\.colorScheme, .dark)
    }
}

#if DEBUG
#Preview {
    HomeView(profile: .sample, onRestartOnboarding: {})
        .environment(Store(mock: .ready))
}
#endif
