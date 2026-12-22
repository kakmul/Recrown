import SwiftUI

/// Which pictures the summary of a scan shows.
nonisolated enum SummaryPictures: Equatable {
    /// The portraits drawn from the photos, and not the photos themselves.
    case portraits([ScanAngle])
    /// The photos as they were taken: this build draws nothing from them.
    case photos
    /// No row of pictures: the model card already shows the one portrait there is.
    case none

    static func shown(tidiesPhotos: Bool, buildsModel: Bool) -> SummaryPictures {
        guard tidiesPhotos else { return .photos }
        return buildsModel ? .portraits(ScanAngle.drawnViews) : .none
    }

    /// The portraits that get a tile. While they are being drawn, or before the phone has
    /// been looked through for them, each one that is asked for has its place. After
    /// that, only the ones that were drawn do: a view the picture service turned down
    /// leaves no empty tile behind.
    static func tiles(of views: [ScanAngle], drawn: Set<ScanAngle>, isDrawing: Bool, hasLooked: Bool) -> [ScanAngle] {
        isDrawing || !hasLooked ? views : views.filter(drawn.contains)
    }
}

/// What a finished scan holds, shown once it has been saved. Everything on it is something
/// the scan really contains: the portraits drawn from its photos (said to be drawn, since
/// they are not photos), the 3D model built from them, when the photos were taken, what
/// the photo check found and when the next scan is due. It makes no claim about the hair
/// itself.
struct ScanSummaryView: View {
    let scan: Scan
    var profile: UserProfile?
    var store = ScanStore.shared
    var builder = HeadModelBuilder.shared
    var primaryTitle = "Continue"
    /// Debug builds only: starts the onboarding over. It is here as well as on Home
    /// because someone who hasn't subscribed never reaches Home.
    var onRestartOnboarding: (() -> Void)? = nil
    var onContinue: () -> Void

    @State private var images: [ScanAngle: UIImage] = [:]
    /// The portraits drawn for this scan so far.
    @State private var portraits: [ScanAngle: UIImage] = [:]
    /// True once the phone has been looked through for the portraits.
    @State private var hasLooked = false
    @State private var appeared = false

    var body: some View {
        ZStack {
            ImmersiveBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    ScanModelCard(scan: scan, store: store, builder: builder)
                        .padding(.top, 24)
                        .reveal(appeared, delay: 0.06)
                    pictures
                        .padding(.top, 12)
                    facts
                        .padding(.top, 12)
                        .reveal(appeared, delay: 0.3)
                    Text([
                        "Your photos are stored on this iPhone.",
                        builder.disclosure,
                        "Recrown tracks changes over time. It doesn’t diagnose or treat any condition.",
                    ].compactMap { $0 }.joined(separator: " "))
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
            if shown == .photos {
                images = await Self.loadImages(of: scan, from: store)
            }
            appeared = true
        }
        .task(id: stage) {
            // The portraits are looked for again whenever the build moves on, since that is
            // when new ones have been drawn.
            guard case .portraits = shown else { return }
            portraits = await Self.loadPortraits(of: scan, from: store)
            hasLooked = true
        }
    }

    /// Which pictures this build shows for a scan.
    private var shown: SummaryPictures {
        SummaryPictures.shown(tidiesPhotos: builder.tidiesPhotos, buildsModel: builder.isAvailable)
    }

    private var isDrawing: Bool {
        builder.status(of: scan) == .tidying
    }

    /// How far the scan's model has got, leaving out the progress of the build itself.
    private var stage: Int {
        switch builder.status(of: scan) {
        case .none: 0
        case .tidying: 1
        case .building: 2
        case .ready: 3
        case .failed: 4
        }
    }

    private static func loadPortraits(of scan: Scan, from store: ScanStore) async -> [ScanAngle: UIImage] {
        await Task.detached(priority: .userInitiated) {
            var images: [ScanAngle: UIImage] = [:]
            for portrait in store.portraits(of: scan, maxPixel: 700) {
                images[portrait.view] = portrait.image
            }
            return images
        }.value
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

    @ViewBuilder private var pictures: some View {
        switch shown {
        case .portraits(let views):
            let tiles = SummaryPictures.tiles(
                of: views,
                drawn: Set(portraits.keys),
                isDrawing: isDrawing,
                hasLooked: hasLooked
            )
            if !tiles.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    portraitRow(tiles)
                    Text(portraits.isEmpty
                        ? "OpenAI is drawing these from your photos."
                        : "OpenAI drew these from your photos, so details can differ from you.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .reveal(appeared, delay: 0.3)
                }
            }
        case .photos:
            photoRow
        case .none:
            EmptyView()
        }
    }

    /// The drawn portraits in a row that scrolls sideways, running out to the screen's
    /// edges. The photos they were drawn from are not shown.
    private func portraitRow(_ views: [ScanAngle]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Array(views.enumerated()), id: \.element) { index, view in
                    PortraitTile(view: view, image: portraits[view])
                        .frame(width: 132)
                        .reveal(appeared, delay: 0.1 + Double(index) * 0.05)
                }
            }
            .padding(.horizontal, Theme.screenPadding)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.screenPadding)
    }

    /// The photos in a row that scrolls sideways, running out to the screen's edges. Only
    /// a build that draws no portraits shows them.
    private var photoRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Array(scan.photos.enumerated()), id: \.element.angle) { index, photo in
                    PhotoTile(photo: photo, image: images[photo.angle])
                        .frame(width: 132)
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

/// One of the portraits drawn for the scan, or the place it will take while it is drawn.
private struct PortraitTile: View {
    let view: ScanAngle
    let image: UIImage?

    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    private var name: String {
        switch view {
        case .front, .top: "Portrait of your head from the front, drawn from your photos"
        case .left: "Portrait of the left side of your head, drawn from your photos"
        case .right: "Portrait of the right side of your head, drawn from your photos"
        case .back: "Portrait of the back of your head, drawn from your photos"
        }
    }

    var body: some View {
        // The portraits are two wide by three tall, and so is the tile: nothing is cut off.
        Theme.surface
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    ProgressView()
                        .tint(Theme.gold)
                }
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
            }
            .overlay(alignment: .bottomLeading) {
                Text(view.title)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(12)
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .animation(.smooth(duration: 0.3), value: image != nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(image == nil ? "Being drawn" : "")
    }
}

/// One view of the scan: its photo, its name and what the photo check made of it.
private struct PhotoTile: View {
    let photo: ScanPhoto
    let image: UIImage?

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
                shape.strokeBorder(Theme.stroke, lineWidth: 1)
            }
            .animation(.smooth(duration: 0.3), value: image != nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(photo.angle.title) view")
            .accessibilityValue(issue.map { "\($0.title). \($0.advice)" } ?? "Light and focus look fine")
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
