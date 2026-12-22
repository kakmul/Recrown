import StoreKit
import SwiftUI

struct HomeView: View {
    let profile: UserProfile
    var onRestartOnboarding: () -> Void

    @Environment(Store.self) private var store
    @State private var showsPaywall = false
    @State private var showsManageSubscription = false
    @State private var showsScan = false
    @State private var baseline = ScanStore.shared.baseline
    @State private var appeared = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .reveal(appeared, delay: 0)

                heroSection
                    .padding(.top, 20)
                    .reveal(appeared, delay: 0.06)

                if baseline != nil {
                    statsRow
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.12)

                    nextScanCard
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.18)
                }

                focusZonesSection
                    .padding(.top, 16)
                    .reveal(appeared, delay: 0.24)

                if !profile.treatments.isEmpty && !profile.treatments.contains(.nothing) {
                    treatmentsSection
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.30)
                }

                insightsSection
                    .padding(.top, 16)
                    .reveal(appeared, delay: 0.36)

                plusCard
                    .padding(.top, 16)
                    .reveal(appeared, delay: 0.42)

                #if DEBUG
                Button("Restart onboarding", action: onRestartOnboarding)
                    .buttonStyle(QuietButtonStyle())
                    .padding(.top, 20)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallView(profile: profile, entry: .upgrade) {
                showsPaywall = false
            }
        }
        .fullScreenCover(isPresented: $showsScan) {
            ScanJourney(profile: profile, doneTitle: "Done") { _ in
                WindowAppearance.setDark(false)
                baseline = ScanStore.shared.baseline
                showsScan = false
            }
        }
        .manageSubscriptionsSheet(isPresented: $showsManageSubscription)
        .onAppear { appeared = true }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    LogoMark(color: Theme.gold)
                        .frame(width: 20, height: 20)
                    Text("Recrown")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.inkTertiary)
                }
                Text(profile.firstName.isEmpty ? "\(greeting)." : "\(greeting), \(profile.firstName).")
                    .font(.serif(.title2))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Spacer()

            if store.isPlus {
                PlusBadge()
            }
        }
    }

    // MARK: - Hero

    @ViewBuilder
    private var heroSection: some View {
        if let baseline {
            baselineHero(for: baseline)
        } else {
            firstScanHero
        }
    }

    private var firstScanHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeadModelView(bleed: 80)
                .frame(height: 220)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                Eyebrow("Get started")
                Text("Take your baseline scan")
                    .font(.serif(.title3))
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
                .padding(.top, 16)
            }
        }
        .stageCard()
    }

    private func baselineHero(for scan: Scan) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ScanModelCard(scan: scan)

            ScanStrip(scan: scan)
                .padding(.top, 12)
        }
        .stageCard()
    }

    // MARK: - Stats Row

    private var statsRow: some View {
        let scan = baseline!
        let daysSince = Calendar.current.dateComponents([.day], from: scan.date, to: .now).day ?? 0
        return HStack(spacing: 10) {
            StatTile(
                icon: "clock",
                value: daysSince == 0 ? "Today" : "\(daysSince)d",
                label: "Since scan"
            )
            StatTile(
                icon: "camera.viewfinder",
                value: "\(scan.photos.count)",
                label: "Photos"
            )
            StatTile(
                icon: "scope",
                value: profile.tracksWholeScalp ? "All" : "\(profile.zones.count)",
                label: "Zones"
            )
        }
    }

    // MARK: - Next Scan

    private var nextScanCard: some View {
        let scan = baseline!
        let cadence = profile.cadence ?? .monthly
        let nextDate = cadence.nextScan(after: scan.date)
        let daysUntil = max(0, Calendar.current.dateComponents([.day], from: .now, to: nextDate).day ?? 0)
        let isPastDue = nextDate < .now

        return Button {
            showsScan = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(isPastDue ? Theme.gold.opacity(0.15) : Theme.brand.opacity(0.12))
                        .frame(width: 52, height: 52)
                    if isPastDue {
                        Image(systemName: "exclamationmark")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Theme.gold)
                    } else {
                        Text("\(daysUntil)")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.brand)
                    }
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(isPastDue ? "Scan overdue" : "Next scan")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(isPastDue
                        ? "Your \(cadence.title.lowercased()) scan was due \(nextDate.formatted(date: .abbreviated, time: .omitted))."
                        : daysUntil == 0
                            ? "Due today. Tap to scan."
                            : "\(daysUntil) day\(daysUntil == 1 ? "" : "s") until your \(cadence.title.lowercased()) check-in.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
            }
            .card(padding: 16)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Focus Zones

    private var focusZonesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Focus zones", icon: "scope")
            HStack(spacing: 14) {
                ScalpMapView(
                    selected: profile.focusZones,
                    showsLabels: true,
                    zoneFill: Theme.surface,
                    gapColor: Theme.surface
                )
                .frame(width: 120)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(ScalpZone.allCases.filter { profile.focusZones.contains($0) }) { zone in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Theme.brand)
                                .frame(width: 6, height: 6)
                            Text(zone.title)
                                .font(.system(.subheadline, weight: .medium))
                                .foregroundStyle(Theme.ink)
                        }
                    }
                    if profile.tracksWholeScalp {
                        Text("Tracking your entire scalp")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .card(padding: 16)
        }
    }

    // MARK: - Treatments

    private var treatmentsSection: some View {
        let active = Treatment.allCases.filter { profile.treatments.contains($0) && $0 != .nothing }
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Your routine", icon: "leaf")
            VStack(spacing: 0) {
                ForEach(Array(active.enumerated()), id: \.element) { index, treatment in
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.stroke)
                            .frame(height: 1)
                            .padding(.leading, 50)
                    }
                    TreatmentRow(treatment: treatment)
                }
            }
            .card(padding: 0)
        }
    }

    // MARK: - Insights

    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Your plan", icon: "lightbulb")
            VStack(spacing: 10) {
                if let goal = profile.goal {
                    InsightRow(icon: "target", text: goal.title)
                }
                if let cadence = profile.cadence {
                    InsightRow(icon: "calendar", text: "\(cadence.title) scans")
                }
                if let span = profile.trackingSpan {
                    InsightRow(icon: "timer", text: "Tracking for \(span.title.lowercased())")
                }
                if let hair = profile.hairSummary {
                    InsightRow(icon: "comb", text: hair)
                }
                if let duration = profile.duration {
                    InsightRow(icon: "clock.arrow.trianglehead.counterclockwise.rotate.90", text: "Started \(duration.title.lowercased())")
                }
            }
            .card(padding: 16)
        }
    }

    // MARK: - Plus Card

    @ViewBuilder
    private var plusCard: some View {
        if store.isPlus {
            Button {
                showsManageSubscription = true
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
                        Text("Active. Tap to manage your subscription.")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }
                .card(padding: 16)
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        } else {
            Button {
                showsPaywall = true
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        LogoMark(color: Theme.gold)
                            .frame(width: 28, height: 28)
                        Text("Recrown Plus")
                            .font(.serif(.title3))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.inkTertiary)
                    }
                    Text("Unlimited scans, comparisons, and trends. Track your progress over time.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    HStack(spacing: 16) {
                        PlusFeature(icon: "camera.viewfinder", text: "Unlimited scans")
                        PlusFeature(icon: "arrow.left.arrow.right", text: "Comparisons")
                        PlusFeature(icon: "chart.line.uptrend.xyaxis", text: "Trends")
                    }
                    .padding(.top, 14)
                }
                .padding(20)
                .background {
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.gold.opacity(0.08), Theme.gold.opacity(0.02)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(Theme.gold.opacity(0.25), lineWidth: 1)
                }
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
    }
}

// MARK: - Supporting Views

private struct PlusBadge: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 12))
            Text("Plus")
                .font(.system(.caption, weight: .bold))
        }
        .foregroundStyle(Theme.brand)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Theme.brand.opacity(0.1), in: Capsule())
    }
}

private struct StatTile: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.brand)
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.system(.caption2, weight: .medium))
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.brand)
            Text(title)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(Theme.inkSecondary)
                .textCase(.uppercase)
                .tracking(1)
        }
    }
}

private struct TreatmentRow: View {
    let treatment: Treatment

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 32, height: 32)
                .background(Theme.selectedFill, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(treatment.shortTitle)
                    .font(.system(.body, weight: .medium))
                    .foregroundStyle(Theme.ink)
                if let subtitle = treatment.subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch treatment {
        case .minoxidil: "drop"
        case .finasteride, .spironolactone: "pills"
        case .supplements: "leaf"
        case .medicatedShampoo: "bubbles.and.sparkles"
        case .microneedling: "wand.and.rays"
        case .lightTherapy: "light.max"
        case .inClinic: "cross.case"
        case .transplant: "scissors"
        case .nothing: "minus"
        }
    }
}

private struct InsightRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 24)
            Text(text)
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(Theme.ink)
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PlusFeature: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.gold)
            Text(text)
                .font(.system(.caption2, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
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
