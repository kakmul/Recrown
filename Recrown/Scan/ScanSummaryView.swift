import SwiftUI

/// What a finished scan holds, shown once it has been saved. Everything on it is something
/// the scan really contains: its photos as they were taken, when that was, what the photo
/// check found and when the next scan is due. It makes no claim about the hair itself. The
/// AI portrait, for someone who asked for one, says that it is drawn.
struct ScanSummaryView: View {
    let scan: Scan
    var profile: UserProfile?
    var store = ScanStore.shared
    var primaryTitle = "Continue"
    /// Debug builds only: starts the onboarding over. It is here as well as on Home
    /// because someone who hasn't subscribed never reaches Home.
    var onRestartOnboarding: (() -> Void)? = nil
    var onContinue: () -> Void

    @State private var images: [ScanAngle: UIImage] = [:]
    /// The view that is shown large.
    @State private var angle: ScanAngle
    /// Whether the portrait is the large picture, where there is one. A photo that is tapped
    /// takes its place.
    @State private var prefersPortrait = true
    @State private var appeared = false

    private var studio: PortraitStudio { .shared }
    private var portrait: PortraitCutout? { studio.pictures(of: scan).clear }
    private var showsPortrait: Bool { prefersPortrait && portrait != nil }

    init(
        scan: Scan,
        profile: UserProfile? = nil,
        store: ScanStore = .shared,
        primaryTitle: String = "Continue",
        onRestartOnboarding: (() -> Void)? = nil,
        onContinue: @escaping () -> Void
    ) {
        self.scan = scan
        self.profile = profile
        self.store = store
        self.primaryTitle = primaryTitle
        self.onRestartOnboarding = onRestartOnboarding
        self.onContinue = onContinue
        _angle = State(initialValue: scan.cover)
    }

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    stage
                        .frame(height: 340)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                        .reveal(appeared, delay: 0.06)
                    PortraitNote(scan: scan, store: store)
                        .padding(.top, 14)
                        .reveal(appeared, delay: 0.08)
                    photoRow
                        .padding(.top, 16)
                    facts
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.3)
                    Text("\(ScanStore.privacyNote) Recrown tracks changes over time. It doesn’t diagnose or treat any condition.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 18)
                        .reveal(appeared, delay: 0.36)
                    #if DEBUG
                    if let onRestartOnboarding {
                        Button("Restart onboarding", action: onRestartOnboarding)
                            .buttonStyle(QuietButtonStyle())
                            .padding(.top, 14)
                            .reveal(appeared, delay: 0.4)
                    }
                    #endif
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 28)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footer
            }
        }
        .environment(\.colorScheme, .dark)
        .darkWindow()
        .sensoryFeedback(.success, trigger: appeared) { _, isShown in isShown }
        .task {
            images = await Self.loadImages(of: scan, from: store)
            appeared = true
        }
        .sensoryFeedback(.selection, trigger: angle)
        .asksForPortrait(of: scan, in: store, isReady: appeared)
    }

    private static func loadImages(of scan: Scan, from store: ScanStore) async -> [ScanAngle: UIImage] {
        await Task.detached(priority: .userInitiated) {
            var images: [ScanAngle: UIImage] = [:]
            for photo in scan.photos {
                images[photo.angle] = store.image(photo.angle, in: scan, maxPixel: 700)
            }
            return images
        }.value
    }

    // MARK: - Pieces

    private var heading: some View {
        let name = profile?.firstName ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            Eyebrow("Scan saved")
            Text(name.isEmpty ? "Your baseline is set." : "\(name), your baseline is set.")
                .font(.serif(.title))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            Text("Every scan from here on is compared against the \(scan.photos.count) photos you took.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .reveal(appeared, delay: 0)
    }

    private var stage: some View {
        ZStack {
            if showsPortrait, let portrait {
                PortraitPicture(cutout: portrait, bleed: 40)
                    .transition(.opacity)
            } else {
                ScanStagePhoto(scan: scan, angle: angle, store: store)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: showsPortrait)
    }

    /// The photos in a row that scrolls sideways, running out to the screen's edges, with the
    /// portrait before them where there is one. The one that is tapped is shown large above.
    private var photoRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                if let portrait {
                    Button {
                        prefersPortrait = true
                    } label: {
                        PortraitTile(portrait: portrait, isSelected: showsPortrait)
                    }
                    .buttonStyle(PressScaleStyle())
                    .frame(width: 116)
                }
                ForEach(Array(scan.photos.enumerated()), id: \.element.angle) { index, photo in
                    Button {
                        angle = photo.angle
                        prefersPortrait = false
                    } label: {
                        PhotoTile(photo: photo, image: images[photo.angle], isSelected: !showsPortrait && photo.angle == angle)
                    }
                    .buttonStyle(PressScaleStyle())
                    .frame(width: 116)
                    .reveal(appeared, delay: 0.1 + Double(index) * 0.05)
                }
            }
            .padding(.horizontal, Theme.screenPadding)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.screenPadding)
    }

    private var facts: some View {
        let cadence = profile?.cadence ?? .monthly
        return VStack(spacing: 0) {
            FactRow(
                symbol: "calendar",
                label: "Captured",
                value: scan.date.formatted(date: .abbreviated, time: .shortened)
            )
            divider
            FactRow(
                symbol: "checkmark.seal",
                label: "Photo check",
                value: photoCheck
            )
            if let profile {
                divider
                FactRow(
                    symbol: "scope",
                    label: "Focus zones",
                    value: profile.focusZonesSummary
                )
            }
            divider
            FactRow(
                symbol: "arrow.clockwise",
                label: "Next scan",
                value: "\(cadence.nextScan(after: scan.date).formatted(date: .abbreviated, time: .omitted)) · \(cadence.title)"
            )
        }
        .card(padding: 0)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(height: 1)
            .padding(.leading, 64)
    }

    /// What the on-device measurement of the photos found.
    private var photoCheck: String {
        let flagged = scan.flagged
        if flagged.isEmpty {
            return "Light and focus look fine in all \(scan.photos.count) views"
        }
        let notes = flagged.compactMap { photo in
            photo.quality?.issue.map { "\(photo.angle.title): \($0.title.lowercased())" }
        }
        return ListFormatter.localizedString(byJoining: notes)
    }

    private var footer: some View {
        Button(primaryTitle, action: onContinue)
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .background {
                // Lets the summary dissolve behind the button instead of being cut off.
                LinearGradient(
                    stops: [
                        .init(color: Theme.stage.opacity(0), location: 0),
                        .init(color: Theme.stage, location: 0.28),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
            .reveal(appeared, delay: 0.4)
    }
}

/// The AI portrait in the row of photos, named so it isn't taken for one of them.
private struct PortraitTile: View {
    let portrait: PortraitCutout
    let isSelected: Bool

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        Theme.surface
            .aspectRatio(0.75, contentMode: .fit)
            .overlay(alignment: .top) {
                Image(uiImage: portrait.image)
                    .resizable()
                    .scaledToFill()
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
            }
            .overlay(alignment: .bottomLeading) {
                Text("AI portrait")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(12)
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(isSelected ? Theme.gold : Theme.stroke, lineWidth: isSelected ? 2 : 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("AI portrait, drawn from your photos")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// One view of the scan: its photo, its name and what the photo check made of it.
private struct PhotoTile: View {
    let photo: ScanPhoto
    let image: UIImage?
    let isSelected: Bool

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        let issue = photo.quality?.issue
        Theme.surface
            .aspectRatio(0.75, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(photo.angle.title)
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                    if let issue {
                        Text(issue.title)
                            .font(.system(.caption2, weight: .medium))
                            .foregroundStyle(Theme.gold)
                    }
                }
                .padding(12)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: issue == nil ? "checkmark" : "exclamationmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(issue == nil ? Theme.onBrand : Theme.stage)
                    .frame(width: 24, height: 24)
                    .background(issue == nil ? Theme.brand : Theme.gold, in: Circle())
                    .padding(10)
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(isSelected ? Theme.gold : Theme.stroke, lineWidth: isSelected ? 2 : 1)
            }
            .animation(.smooth(duration: 0.3), value: image != nil)
            .animation(.snappy(duration: 0.2), value: isSelected)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(photo.angle.title) view")
            .accessibilityValue(issue.map { "\($0.title). \($0.advice)" } ?? "Light and focus look fine")
            .accessibilityHint("Shows this photo large")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct FactRow: View {
    let symbol: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.brand)
                .frame(width: 32, height: 32)
                .background(Theme.selectedFill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(.footnote, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Text(value)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Summary") {
    if let sample = ScanSamples.storedScan() {
        ScanSummaryView(scan: sample.scan, profile: .sample, store: sample.store, onContinue: {})
    }
}
#endif
