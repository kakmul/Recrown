import SwiftUI

/// One scan on the dark stage: one of its views large up top, all five in a row to pick from,
/// then what else the scan holds. A first scan is shown the way it was drawn, with a button to
/// the photos as they were taken, since those are the record.
struct ScanDetailView: View {
    let scan: Scan
    let profile: UserProfile

    @Environment(MainModel.self) private var main
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false
    @State private var compares = false
    @State private var appeared = false
    /// The view that is shown large.
    @State private var angle: ScanAngle
    /// Whether the photos are shown although there are drawn pictures.
    @State private var showsPhotos = false

    /// Whether any view of this scan was drawn.
    private var isDrawn: Bool {
        scan.photos.contains { PortraitStudio.shared.picture($0.angle, of: scan) != nil }
    }

    init(scan: Scan, profile: UserProfile) {
        self.scan = scan
        self.profile = profile
        _angle = State(initialValue: scan.cover)
    }

    private var isBaseline: Bool {
        scan.id == main.baseline?.id
    }

    /// Days from the baseline to this scan.
    private var daysAfterBaseline: Int? {
        guard !isBaseline, let baseline = main.baseline else { return nil }
        return Calendar.current.dateComponents([.day], from: baseline.date, to: scan.date).day
    }

    var body: some View {
        ZStack(alignment: .top) {
            ImmersiveBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PortraitStage(scan: scan, angle: angle, store: main.store, bleed: 40, showsPhoto: showsPhotos)
                        .frame(height: 380)
                        .frame(maxWidth: .infinity)
                        .reveal(appeared, delay: 0)

                    heading
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.06)

                    photos
                        .padding(.top, 24)

                    if !isBaseline {
                        Button {
                            compares = true
                        } label: {
                            Label("Compare with baseline", systemImage: "rectangle.split.2x1")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 24)
                        .reveal(appeared, delay: 0.26)
                    }

                    facts
                        .padding(.top, 28)
                        .reveal(appeared, delay: 0.32)

                    Text("\(ScanStore.privacyNote(inCloud: CloudSync.shared.keepsCopy)) Recrown tracks changes over time. It doesn’t diagnose or treat any condition.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.38)

                    if !isBaseline {
                        Button("Delete this scan", role: .destructive) {
                            confirmsDelete = true
                        }
                        .font(.system(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 10)
                        .reveal(appeared, delay: 0.4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 56)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            // What scrolls up dissolves before it reaches the close button and the clock.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .clear, location: 0.5),
                            .init(color: .black, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 124)
                    Color.black
                }
                .ignoresSafeArea()
            }

            closeButton
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 8)
        }
        .environment(\.colorScheme, .dark)
        .darkWindow()
        .onAppear { appeared = true }
        .sensoryFeedback(.selection, trigger: angle)
        .sensoryFeedback(.selection, trigger: showsPhotos)
        .fullScreenCover(isPresented: $compares) {
            if let baseline = main.baseline {
                CompareView(
                    scans: main.scans,
                    store: main.store,
                    before: baseline,
                    after: scan,
                    angle: angle,
                    title: main.title(of:)
                ) {
                    compares = false
                }
            }
        }
        .confirmationDialog(
            "Delete this scan?",
            isPresented: $confirmsDelete,
            titleVisibility: .visible
        ) {
            Button("Delete scan", role: .destructive) {
                main.delete(scan)
                WindowAppearance.leave()
                dismiss()
            }
        } message: {
            Text(Self.deleteNote(inCloud: CloudSync.shared.keepsCopy))
        }
    }

    /// What deleting a scan removes, said before it does.
    static func deleteNote(inCloud: Bool) -> String {
        inCloud
            ? "Its photos are removed from this iPhone and from Recrown’s cloud storage. This can’t be undone. \(CloudSync.offlineNote)"
            : "Its photos are removed from this iPhone. This can’t be undone."
    }

    // MARK: - Pieces

    private var closeButton: some View {
        HStack {
            Button {
                WindowAppearance.leave()
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.28), in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Close")
            Spacer()
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(main.title(of: scan))
            Text(scan.date.formatted(date: .long, time: .omitted))
                .font(.serif(.title))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    private var subtitle: String {
        let weekday = scan.date.formatted(.dateTime.weekday(.wide))
        let time = scan.date.formatted(date: .omitted, time: .shortened)
        guard let days = daysAfterBaseline else {
            return "\(weekday) at \(time). Every later scan is compared against this one."
        }
        return "\(weekday) at \(time), \(days == 1 ? "1 day" : "\(days) days") after your baseline."
    }

    /// The photos in a row that scrolls sideways, running out to the screen's edges. The one
    /// that is tapped is shown large above.
    private var photos: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(isDrawn && !showsPhotos ? "Drawn by AI from your photos" : "\(scan.photos.count) photos, as you took them")
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isDrawn {
                    Button(showsPhotos ? "Show AI pictures" : "Show my photos") {
                        showsPhotos.toggle()
                    }
                    .foregroundStyle(Theme.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
            }
            .font(.system(.footnote, weight: .semibold))
            .buttonStyle(.plain)
            .reveal(appeared, delay: 0.1)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(scan.photos.enumerated()), id: \.element.angle) { index, photo in
                        PhotoChoice(scan: scan, photo: photo, store: main.store, showsPhoto: showsPhotos, isSelected: photo.angle == angle) {
                            angle = photo.angle
                        }
                        .reveal(appeared, delay: 0.12 + Double(index) * 0.04)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Theme.screenPadding)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.screenPadding)
        }
    }

    /// What the scan holds, one line each, in the way the stage lists things.
    private var facts: some View {
        let flagged = scan.flagged
        let check = flagged.isEmpty
            ? "All \(scan.photos.count) photos are clear enough to compare."
            : "Worth retaking: " + ListFormatter.localizedString(byJoining: flagged.map {
                "\($0.angle.title.lowercased()) (\($0.quality?.issue?.title.lowercased() ?? "unclear"))"
            }) + "."
        let cadence = profile.cadence ?? .monthly
        return VStack(alignment: .leading, spacing: 20) {
            Fact(symbol: "checkmark.seal", title: "Photo check", detail: check)
            Fact(symbol: "scope", title: "Focus zones", detail: profile.focusZonesSummary)
            if scan.id == main.latest?.id {
                Fact(
                    symbol: "arrow.clockwise",
                    title: "Next scan",
                    detail: "\(cadence.nextScan(after: scan.date).formatted(date: .abbreviated, time: .omitted)) · \(cadence.title)"
                )
            }
        }
    }
}

/// One view in the row, with its name and what the photo check made of its photo.
private struct PhotoChoice: View {
    let scan: Scan
    let photo: ScanPhoto
    let store: ScanStore
    let showsPhoto: Bool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ScanPictureView(scan: scan, angle: photo.angle, store: store, maxPixel: 500, cornerRadius: 14, showsPhoto: showsPhoto)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.gold, lineWidth: 2)
                            .opacity(isSelected ? 1 : 0)
                    }
                VStack(alignment: .leading, spacing: 1) {
                    Text(photo.angle.title)
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    if let issue = photo.quality?.issue {
                        Text(issue.title)
                            .font(.footnote)
                            .foregroundStyle(Theme.gold)
                    } else {
                        Text(photo.angle.shows)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
        }
        .buttonStyle(PressScaleStyle())
        .frame(width: 116)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Shows this view large")
    }
}

/// One thing a scan holds: a symbol in a gold ring, a title and a line under it.
private struct Fact: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.gold)
                .frame(width: 30, height: 30)
                .overlay {
                    Circle().strokeBorder(Theme.gold.opacity(0.55), lineWidth: 1)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
