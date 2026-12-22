import SwiftUI

/// The dashboard: where the person stands today. The newest scan and its 3D model, when
/// the next scan is due, today's routine and how far along the journey is. Everything on
/// it comes from what is on this phone: the scans, the plan and what was ticked off.
struct HomeView: View {
    let profile: UserProfile

    @Environment(Store.self) private var store
    @Environment(MainModel.self) private var main
    @Environment(RoutineStore.self) private var routine
    @State private var appeared = false
    /// The scan whose page is open.
    @State private var opened: Scan?

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    private var schedule: ScanSchedule? {
        main.latest.map { ScanSchedule(cadence: profile.cadence ?? .monthly, lastScan: $0.date) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .reveal(appeared, delay: 0)

                if let schedule {
                    nextScanCard(schedule)
                        .padding(.top, 18)
                        .reveal(appeared, delay: 0.06)
                }

                hero
                    .padding(.top, schedule == nil ? 20 : 12)
                    .reveal(appeared, delay: 0.12)

                if schedule != nil {
                    statsRow
                        .padding(.top, 12)
                        .reveal(appeared, delay: 0.16)
                }

                todaySection
                    .padding(.top, 26)
                    .reveal(appeared, delay: 0.22)

                if let baseline = main.baseline {
                    journeySection(Journey(start: baseline.date, span: profile.trackingSpan))
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.28)
                }

                focusZonesSection
                    .padding(.top, 26)
                    .reveal(appeared, delay: 0.34)

                if !store.isPlus {
                    plusCard
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.4)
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
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    LogoMark(color: Theme.gold)
                        .frame(width: 20, height: 20)
                    Text("Recrown")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.inkTertiary)
                    if store.isPlus {
                        PlusBadge()
                    }
                }
                Text(profile.firstName.isEmpty ? "\(greeting)." : "\(greeting), \(profile.firstName).")
                    .font(.serif(.title2))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)

            Button {
                main.tab = .profile
            } label: {
                Avatar(name: profile.firstName, size: 44)
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Profile")
        }
    }

    // MARK: - Hero

    @ViewBuilder
    private var hero: some View {
        if let latest = main.latest {
            // Small on purpose: the dashboard is for where things stand, and the scan's
            // own page has the model at full size.
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    ScanModelTile(scan: latest, store: main.store)
                        .frame(width: 124, height: 156)

                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            opened = latest
                        } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(alignment: .firstTextBaseline) {
                                    Eyebrow(main.scans.count == 1 ? "Your baseline" : "Latest scan")
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.inkTertiary)
                                        .accessibilityHidden(true)
                                }
                                Text(latest.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.serif(.title3))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .padding(.top, 6)
                                Text("\(main.title(of: latest)) · \(latest.photos.count) photos")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.inkSecondary)
                                    .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Opens this scan")

                        Spacer(minLength: 10)

                        ScanStrip(scan: latest, store: main.store, spacing: 5, cornerRadius: 7)
                    }
                    .frame(height: 156)
                }
                HStack(spacing: 10) {
                    Button {
                        main.startScan(isPlus: store.isPlus)
                    } label: {
                        Label("New scan", systemImage: "camera.viewfinder")
                    }
                    .buttonStyle(CompactButtonStyle(isProminent: true))
                    Button {
                        main.tab = .progress
                    } label: {
                        Label("Compare", systemImage: "rectangle.split.2x1")
                    }
                    .buttonStyle(CompactButtonStyle())
                }
            }
            .stageCard(padding: 16)
        } else {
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
                        main.startScan(isPlus: store.isPlus)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 16)
                }
            }
            .stageCard()
        }
    }

    // MARK: - Next scan

    private func nextScanCard(_ schedule: ScanSchedule) -> some View {
        let days = schedule.daysUntilDue()
        let isOverdue = days < 0
        let isDue = days <= 0
        let dueDay = schedule.due.formatted(date: .abbreviated, time: .omitted)
        let title = isOverdue ? "Scan overdue" : days == 0 ? "Scan due today" : "Next scan"
        let detail = isOverdue
            ? "Your \(schedule.cadence.title.lowercased()) scan was due \(dueDay)."
            : days == 0
                ? "Take it in the same light as last time."
                : "\(dueDay) · \(schedule.cadence.title)"

        return Button {
            main.startScan(isPlus: store.isPlus)
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    ProgressRing(
                        value: schedule.elapsed(),
                        lineWidth: 5,
                        color: isDue ? Theme.gold : Theme.brand
                    )
                    if isDue {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.gold)
                    } else {
                        VStack(spacing: -2) {
                            Text("\(days)")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                            Text(days == 1 ? "day" : "days")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.inkSecondary)
                        }
                    }
                }
                .frame(width: 60, height: 60)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkTertiary)
                    .accessibilityHidden(true)
            }
            .card(padding: 16)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the scanner")
    }

    // MARK: - Stats

    private var statsRow: some View {
        let daily = profile.dailyTreatments
        let tracked = main.baseline.map { Journey(start: $0.date, span: nil).day() } ?? 0
        return HStack(spacing: 10) {
            StatTile(icon: "camera.viewfinder", value: "\(main.scans.count)", label: main.scans.count == 1 ? "Scan" : "Scans")
            StatTile(icon: "calendar", value: "\(tracked)", label: tracked == 1 ? "Day tracked" : "Days tracked")
            if daily.isEmpty {
                StatTile(
                    icon: "scope",
                    value: profile.tracksWholeScalp ? "All" : "\(profile.zones.count)",
                    label: "Focus zones"
                )
            } else {
                let streak = routine.log.streak(daily: daily)
                StatTile(icon: "flame", value: "\(streak)", label: "Day streak")
            }
        }
    }

    // MARK: - Today

    private var todaySection: some View {
        let daily = profile.dailyTreatments
        let done = routine.log.done(on: .now)
        let count = daily.filter(done.contains).count
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Today", icon: "checklist", link: "Routine") {
                main.tab = .routine
            }
            if daily.isEmpty {
                Button {
                    main.tab = .routine
                } label: {
                    HStack(spacing: 14) {
                        SymbolBadge(symbol: "leaf", size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.activeTreatments.isEmpty ? "No routine yet" : "Nothing to tick off daily")
                                .font(.system(.body, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(profile.activeTreatments.isEmpty
                                ? "Add what you use and tick it off here each day."
                                : "Log your treatments on the days you do them.")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.inkTertiary)
                            .accessibilityHidden(true)
                    }
                    .card(padding: 16)
                }
                .buttonStyle(PressScaleStyle())
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(count) of \(daily.count) done")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(count == daily.count ? Theme.brand : Theme.inkSecondary)
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                    ForEach(daily) { treatment in
                        RowDivider(inset: 16)
                        RoutineRow(treatment: treatment, isDone: done.contains(treatment)) {
                            routine.toggle(treatment)
                        }
                    }
                }
                .card(padding: 0)
                .animation(.snappy(duration: 0.22), value: count)
                .sensoryFeedback(.selection, trigger: count)
            }
        }
    }

    // MARK: - Journey

    private func journeySection(_ journey: Journey) -> some View {
        let day = journey.day()
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Your journey", icon: "flag.checkered")
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Day \(day)")
                        .font(.serif(.title))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    if let goal = profile.goal {
                        Text(goal.title)
                            .font(.system(.footnote, weight: .medium))
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
                if let progress = journey.progress(), let end = journey.end, let span = profile.trackingSpan {
                    ProgressBar(value: progress)
                        .padding(.top, 14)
                    HStack {
                        Text("Since \(journey.start.formatted(date: .abbreviated, time: .omitted))")
                        Spacer()
                        Text("\(span.title) · \(end.formatted(date: .abbreviated, time: .omitted))")
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(.top, 8)
                } else {
                    Text("Tracking since \(journey.start.formatted(date: .abbreviated, time: .omitted)), for as long as it takes.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
            }
            .card(padding: 18)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Focus zones

    private var focusZonesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Focus zones", icon: "scope", link: "Edit") {
                main.tab = .profile
            }
            HStack(spacing: 14) {
                ScalpMapView(
                    selected: profile.focusZones,
                    showsLabels: false,
                    zoneFill: Theme.surfaceAlt,
                    gapColor: Theme.surface
                )
                .frame(width: 104)

                VStack(alignment: .leading, spacing: 10) {
                    if profile.tracksWholeScalp {
                        Text("Your whole scalp")
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text("Every zone is tracked evenly.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                    } else {
                        ForEach(ScalpZone.allCases.filter { profile.zones.contains($0) }) { zone in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Theme.brand)
                                    .frame(width: 6, height: 6)
                                Text(zone.title)
                                    .font(.system(.subheadline, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .card(padding: 16)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Plus

    private var plusCard: some View {
        Button {
            main.showsPaywall = true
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
                        .accessibilityHidden(true)
                }
                Text("Scan on your rhythm and compare every scan against your baseline.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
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

// MARK: - Shared rows

/// The person's initial on a round evergreen backing.
struct Avatar: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.selectedFill)
            Circle()
                .strokeBorder(Theme.brand.opacity(0.25), lineWidth: 1)
            if let initial = name.first {
                Text(String(initial).uppercased())
                    .font(.system(size: size * 0.42, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.brand)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(Theme.brand)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A treatment with a circle to tick it off.
struct RoutineRow: View {
    let treatment: Treatment
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SymbolBadge(symbol: treatment.symbol)
                VStack(alignment: .leading, spacing: 1) {
                    Text(treatment.shortTitle)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .strikethrough(isDone, color: Theme.inkTertiary)
                    if let subtitle = treatment.subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CheckCircle(isOn: isDone)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Done" : "Not done")
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
#Preview {
    HomeView(profile: .sample)
        .environment(Store(mock: .ready))
        .environment(MainModel())
        .environment(RoutineStore(defaults: nil))
}
#endif
