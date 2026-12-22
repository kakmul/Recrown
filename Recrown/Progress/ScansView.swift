import SwiftUI

/// The Progress tab: the person's record, scan by scan. The baseline next to the newest
/// scan, every scan in order and the scans still to come. The first scan is shown the way it
/// was drawn, but two scans next to each other always as they were photographed. It says
/// nothing about the hair itself: Recrown measures no density.
struct ScansView: View {
    let profile: UserProfile

    @Environment(Store.self) private var store
    @Environment(MainModel.self) private var main
    @State private var angle = ScanAngle.top
    @State private var opened: Scan?
    @State private var comparison: Comparison?
    @State private var appeared = false

    /// Two scans to look at side by side.
    struct Comparison: Identifiable {
        let id = UUID()
        var before: Scan
        var after: Scan
        var angle: ScanAngle
    }

    private var schedule: ScanSchedule? {
        main.latest.map { ScanSchedule(cadence: profile.cadence ?? .monthly, lastScan: $0.date) }
    }

    /// What the pictures on this page are.
    private var picturesNote: String {
        guard let baseline = main.baseline, PortraitStudio.shared.picture(baseline.cover, of: baseline) != nil else {
            return "Photos are shown as you took them."
        }
        return "Pictures of your first scan are drawn by AI from your photos. Two scans are always compared by the photos you took."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(eyebrow: "Progress", title: "Your record") {
                    // No button while the next scan isn't due: the day is under Coming up.
                    if !main.mustWait(cadence: profile.cadence) {
                        Button {
                            main.startScan(isPlus: store.isPlus, cadence: profile.cadence)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.onBrand)
                                .frame(width: 44, height: 44)
                                .background(Theme.brandFill, in: Circle())
                        }
                        .buttonStyle(PressScaleStyle())
                        .accessibilityLabel("New scan")
                    }
                }
                .reveal(appeared, delay: 0)

                if main.scans.isEmpty {
                    emptyState
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.06)
                } else {
                    compareSection
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.06)

                    timelineSection
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.14)

                    if let schedule {
                        upcomingSection(schedule)
                            .padding(.top, 26)
                            .reveal(appeared, delay: 0.22)
                    }

                    Text("\(picturesNote) Light, angle and hair length change how a photo looks, so compare scans taken in similar conditions. Recrown doesn’t diagnose or treat any condition.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.28)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .tabPage()
        .onAppear { appeared = true }
        .fullScreenCover(item: $opened) { scan in
            ScanDetailView(scan: scan, profile: profile)
                .environment(main)
        }
        .fullScreenCover(item: $comparison) { comparison in
            CompareView(
                scans: main.scans,
                store: main.store,
                before: comparison.before,
                after: comparison.after,
                angle: comparison.angle,
                title: main.title(of:)
            ) {
                self.comparison = nil
            }
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 0) {
            SymbolBadge(symbol: "camera.viewfinder", size: 48)
            Text("No scans yet")
                .font(.serif(.title3))
                .foregroundStyle(Theme.ink)
                .padding(.top, 16)
            Text("Your baseline scan is the reference every later scan is compared against. It takes five photos.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Button("Start baseline scan") {
                main.startScan(isPlus: store.isPlus, cadence: profile.cadence)
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 18)
        }
        .card(padding: 20)
    }

    // MARK: - Compare

    @ViewBuilder
    private var compareSection: some View {
        if let baseline = main.baseline, let latest = main.latest {
            VStack(alignment: .leading, spacing: 14) {
                if baseline.id == latest.id {
                    SectionHeader(title: "Compare", icon: "rectangle.split.2x1")
                    firstComparison(baseline)
                } else {
                    SectionHeader(title: "Baseline and latest", icon: "rectangle.split.2x1", link: "Open") {
                        comparison = Comparison(before: baseline, after: latest, angle: angle)
                    }
                    comparisonCard(baseline, latest)
                }
            }
        }
    }

    private func comparisonCard(_ baseline: Scan, _ latest: Scan) -> some View {
        let days = Calendar.current.dateComponents([.day], from: baseline.date, to: latest.date).day ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            Button {
                comparison = Comparison(before: baseline, after: latest, angle: angle)
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    comparisonPhoto(baseline, caption: "Baseline", showsPhoto: true)
                    comparisonPhoto(latest, caption: main.title(of: latest), showsPhoto: true)
                }
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityHint("Opens the two photos to compare")

            AnglePicker(angles: ScanAngle.allCases, selection: $angle)

            Text(days == 1 ? "1 day apart." : "\(days) days apart.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
        }
        .card(padding: 14)
    }

    /// `showsPhoto` where the picture is compared with another scan's.
    private func comparisonPhoto(_ scan: Scan, caption: String, showsPhoto: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ScanPictureView(scan: scan, angle: angle, store: main.store, maxPixel: 700, cornerRadius: 14, showsPhoto: showsPhoto)
            VStack(alignment: .leading, spacing: 1) {
                Text(caption)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(scan.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// With the baseline alone there is nothing to compare yet: its picture sits next to the
    /// place the next scan will take.
    private func firstComparison(_ baseline: Scan) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let due = schedule?.due ?? baseline.date
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                comparisonPhoto(baseline, caption: "Baseline")
                VStack(alignment: .leading, spacing: 8) {
                    Theme.surfaceAlt.opacity(0.5)
                        .aspectRatio(0.75, contentMode: .fit)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.viewfinder")
                                    .font(.system(size: 24, weight: .medium))
                                Text("Scan 2")
                                    .font(.system(.footnote, weight: .semibold))
                            }
                            .foregroundStyle(Theme.inkTertiary)
                        }
                        .clipShape(shape)
                        .overlay {
                            shape.strokeBorder(Theme.inkTertiary.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Scan 2")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text("Due \(due.formatted(date: .abbreviated, time: .omitted))")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            AnglePicker(angles: ScanAngle.allCases, selection: $angle)
            Text("Your second scan lines up next to the baseline here, view by view.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 14)
    }

    // MARK: - Timeline

    private var timelineSection: some View {
        let scans = Array(main.scans.reversed())
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: scans.count == 1 ? "1 scan" : "\(scans.count) scans", icon: "clock.arrow.circlepath")
            VStack(spacing: 0) {
                ForEach(Array(scans.enumerated()), id: \.element.id) { index, scan in
                    if index > 0 {
                        RowDivider(inset: 84)
                    }
                    Button {
                        opened = scan
                    } label: {
                        ScanRow(
                            scan: scan,
                            title: main.title(of: scan),
                            isBaseline: scan.id == main.baseline?.id,
                            baseline: main.baseline,
                            store: main.store
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .card(padding: 0)
        }
    }

    // MARK: - Upcoming

    private func upcomingSection(_ schedule: ScanSchedule) -> some View {
        let dates = schedule.upcoming(3)
        let count = main.scans.count
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Coming up", icon: "calendar")
            VStack(spacing: 0) {
                ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                    if index > 0 {
                        RowDivider(inset: 62)
                    }
                    let days = ScanSchedule.days(to: date)
                    HStack(spacing: 14) {
                        Text("\(count + index + 1)")
                            .font(.system(.footnote, design: .rounded, weight: .bold))
                            .foregroundStyle(index == 0 ? Theme.onBrand : Theme.inkSecondary)
                            .frame(width: 32, height: 32)
                            .background(index == 0 ? Theme.brandFill : Theme.ink.opacity(0.06), in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Scan \(count + index + 1)")
                                .font(.system(.body, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text(date.formatted(date: .abbreviated, time: .omitted))
                                .font(.footnote)
                                .foregroundStyle(Theme.inkSecondary)
                        }
                        Spacer()
                        Text(days < 0 ? "Overdue" : DayDistance.phrase(days))
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(days <= 0 ? Theme.gold : Theme.inkSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .card(padding: 0)
            Text("\(schedule.cadence.title) scans. The scanner opens on the day one is due. Change the rhythm in Profile.")
                .font(.footnote)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

nonisolated extension ScanSchedule {
    /// Whole days from today to a day.
    static func days(to date: Date, from now: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
    }
}

/// One scan in the list: its view from above, when it was taken and what the photo check
/// found.
private struct ScanRow: View {
    let scan: Scan
    let title: String
    let isBaseline: Bool
    let baseline: Scan?
    let store: ScanStore

    private var detail: String {
        let flagged = scan.flagged.count
        let check = flagged == 0
            ? "\(scan.photos.count) photos"
            : "\(flagged) of \(scan.photos.count) photos worth retaking"
        guard !isBaseline, let baseline else { return check }
        let days = Calendar.current.dateComponents([.day], from: baseline.date, to: scan.date).day ?? 0
        return "Day \(days + 1) · \(check)"
    }

    var body: some View {
        HStack(spacing: 14) {
            ScanPictureView(scan: scan, angle: scan.photos.contains { $0.angle == .top } ? .top : (scan.photos.first?.angle ?? .front), store: store, maxPixel: 240, cornerRadius: 10)
                .frame(width: 54)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(scan.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    if isBaseline {
                        Tag(text: "Baseline")
                    }
                }
                Text(isBaseline ? detail : "\(title) · \(detail)")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.inkTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
#Preview {
    ScansView(profile: .sample)
        .environment(Store(mock: .ready))
        .environment(MainModel())
}
#endif
