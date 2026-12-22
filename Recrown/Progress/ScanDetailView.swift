import SwiftUI

/// One scan on the dark stage: its 3D model up top with the scan travelling over it, then
/// what the scan holds, its photos as they were taken first.
///
/// The head is only shown when it is this scan's own model. Nothing is drawn on it that
/// was not measured: no density map, since Recrown measures none. A scan whose model
/// isn't there yet gets the card that says where it stands in the head's place.
struct ScanDetailView: View {
    let scan: Scan
    let profile: UserProfile
    var builder = HeadModelBuilder.shared

    @Environment(MainModel.self) private var main
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false
    @State private var compares = false
    @State private var appeared = false

    private var isBaseline: Bool {
        scan.id == main.baseline?.id
    }

    /// The file of this scan's model, once it has been built.
    private var model: URL? {
        if case .ready(let file) = builder.status(of: scan) { return file }
        return nil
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
                    hero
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

                    Text([
                        "Your photos are stored on this iPhone.",
                        builder.disclosure,
                        "Recrown tracks changes over time. It doesn’t diagnose or treat any condition.",
                    ].compactMap { $0 }.joined(separator: " "))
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
        .task(id: scan.id) {
            builder.restore(scan, in: main.store)
            appeared = true
        }
        .fullScreenCover(isPresented: $compares) {
            if let baseline = main.baseline {
                CompareView(
                    scans: main.scans,
                    store: main.store,
                    before: baseline,
                    after: scan,
                    angle: .top,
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
                dismiss()
            }
        } message: {
            Text("Its photos and its 3D model are removed from this iPhone. This can’t be undone.")
        }
    }

    // MARK: - Pieces

    private var closeButton: some View {
        HStack {
            Button {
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

    /// The scan's own model on the stage, or the card that says where the model stands.
    @ViewBuilder
    private var hero: some View {
        if let model {
            HeadModelView(showsHint: true, bleed: 110, file: model)
                .frame(height: 300)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) {
                    Label(
                        builder.isSample ? "Sample model for testing" : "Your 3D model",
                        systemImage: "person.crop.circle.badge.checkmark"
                    )
                    .font(.system(.caption, weight: .medium))
                    .foregroundStyle(Theme.inkSecondary)
                    // It sits on top of the chest, so it brings its own dark backing.
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.32), in: Capsule())
                    .allowsHitTesting(false)
                }
        } else {
            ScanModelCard(scan: scan, store: main.store, builder: builder)
                .padding(.top, 8)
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

    /// The photos in a row that scrolls sideways, running out to the screen's edges.
    private var photos: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(scan.photos.count) photos, as you took them")
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
                .reveal(appeared, delay: 0.1)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(scan.photos.enumerated()), id: \.element.angle) { index, photo in
                        VStack(alignment: .leading, spacing: 8) {
                            ScanPhotoView(scan: scan, angle: photo.angle, store: main.store, maxPixel: 800, cornerRadius: 16)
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
                                }
                            }
                        }
                        .frame(width: 168)
                        .accessibilityElement(children: .combine)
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
            if let modelNote {
                Fact(symbol: "cube.transparent", title: "3D model", detail: modelNote)
            }
            if scan.id == main.latest?.id {
                Fact(
                    symbol: "arrow.clockwise",
                    title: "Next scan",
                    detail: "\(cadence.nextScan(after: scan.date).formatted(date: .abbreviated, time: .omitted)) · \(cadence.title)"
                )
            }
        }
    }

    /// What this scan's model was built from. Missing while there is no model.
    private var modelNote: String? {
        guard model != nil else { return nil }
        if builder.isSample {
            return "A sample model for testing. It was not built from your photos."
        }
        let wasDrawn = FileManager.default.fileExists(atPath: main.store.portraitURL(.front, for: scan).path)
        return wasDrawn
            ? "Built from portraits OpenAI drew from your photos, so details can differ from you. Drag to turn it, pinch to zoom."
            : "Built from your photos. Drag to turn it, pinch to zoom."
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
