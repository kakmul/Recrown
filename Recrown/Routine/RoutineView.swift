import SwiftUI

/// The Routine tab: the treatments the person uses, ticked off day by day. It keeps a
/// record of what they tapped and nothing more: it gives no advice on what to use or how.
struct RoutineView: View {
    let profile: UserProfile
    var onUpdateProfile: (UserProfile) -> Void

    @Environment(RoutineStore.self) private var routine
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var editsRoutine = false
    @State private var appeared = false

    private var daily: [Treatment] { profile.dailyTreatments }
    private var occasional: [Treatment] { profile.occasionalTreatments }
    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(eyebrow: "Routine", title: isToday ? "Today" : day.formatted(.dateTime.weekday(.wide))) {
                    Button {
                        editsRoutine = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .background(Theme.ink.opacity(0.06), in: Circle())
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("Edit routine")
                }
                .reveal(appeared, delay: 0)

                if profile.activeTreatments.isEmpty {
                    emptyState
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.06)
                } else {
                    weekStrip
                        .padding(.top, 20)
                        .reveal(appeared, delay: 0.06)

                    if !daily.isEmpty {
                        statsRow
                            .padding(.top, 12)
                            .reveal(appeared, delay: 0.1)

                        checklist(title: "Daily", icon: "sun.max", treatments: daily)
                            .padding(.top, 26)
                            .reveal(appeared, delay: 0.16)
                    }

                    if !occasional.isEmpty {
                        checklist(title: "When you do them", icon: "calendar.badge.clock", treatments: occasional)
                            .padding(.top, 26)
                            .reveal(appeared, delay: 0.22)
                    }

                    if profile.treatments.contains(.transplant) {
                        HStack(spacing: 14) {
                            SymbolBadge(symbol: Treatment.transplant.symbol)
                            Text("Hair transplant is part of your plan. There’s nothing to tick off for it day to day.")
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 16)
                        .padding(.top, 16)
                        .reveal(appeared, delay: 0.26)
                    }

                    if !daily.isEmpty {
                        monthSection
                            .padding(.top, 26)
                            .reveal(appeared, delay: 0.3)
                    }

                    Text("Recrown keeps a record of what you tick off. It doesn’t tell you what to use: follow your doctor’s directions or the product label.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 22)
                        .reveal(appeared, delay: 0.34)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .tabPage()
        .onAppear {
            appeared = true
            // Coming back to the tab shows today, also when it was left open overnight.
            day = Calendar.current.startOfDay(for: .now)
        }
        .sheet(isPresented: $editsRoutine) {
            TreatmentsEditor(treatments: profile.treatments) { treatments in
                var changed = profile
                changed.treatments = treatments
                onUpdateProfile(changed)
            }
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 0) {
            SymbolBadge(symbol: "leaf", size: 48)
            Text("No routine yet")
                .font(.serif(.title3))
                .foregroundStyle(Theme.ink)
                .padding(.top, 16)
            Text("Add the treatments you use and tick them off each day. Next to your scans, the record shows what you were doing when.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Button("Add what you use") {
                editsRoutine = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 18)
        }
        .card(padding: 20)
    }

    // MARK: - Week

    /// The last seven days, today last. Tapping one shows, and edits, that day.
    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(RoutineLog.lastDays(7), id: \.self) { date in
                let isSelected = Calendar.current.isDate(date, inSameDayAs: day)
                let fraction = routine.log.fraction(on: date, daily: daily)
                let logged = !routine.log.done(on: date).isEmpty
                Button {
                    day = date
                } label: {
                    VStack(spacing: 8) {
                        Text(date.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(.caption, weight: .semibold))
                            .foregroundStyle(isSelected ? Theme.ink : Theme.inkTertiary)
                        ZStack {
                            if daily.isEmpty {
                                Circle()
                                    .fill(logged ? Theme.brand.opacity(0.16) : Color.clear)
                                Circle()
                                    .strokeBorder(Theme.stroke, lineWidth: 3)
                            } else {
                                ProgressRing(value: fraction, lineWidth: 3)
                            }
                            Text(date.formatted(.dateTime.day()))
                                .font(.system(.footnote, design: .rounded, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                        }
                        .frame(width: 36, height: 36)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        isSelected ? Theme.selectedFill : Color.clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                .accessibilityValue(daily.isEmpty
                    ? (logged ? "Something logged" : "Nothing logged")
                    : "\(Int((fraction * 100).rounded())) percent done")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .card(padding: 6)
        .animation(.snappy(duration: 0.2), value: day)
        .sensoryFeedback(.selection, trigger: day)
    }

    private var statsRow: some View {
        let streak = routine.log.streak(daily: daily)
        let week = routine.log.completeDays(inLast: 7, daily: daily)
        let month = routine.log.completeDays(inLast: 28, daily: daily)
        return HStack(spacing: 10) {
            StatTile(icon: "flame", value: "\(streak)", label: "Day streak")
            StatTile(icon: "calendar", value: "\(week)/7", label: "This week")
            StatTile(icon: "chart.bar", value: "\(month)/28", label: "Last 4 weeks")
        }
    }

    // MARK: - Checklist

    private func checklist(title: String, icon: String, treatments: [Treatment]) -> some View {
        let done = routine.log.done(on: day)
        let count = treatments.filter(done.contains).count
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, icon: icon)
            VStack(spacing: 0) {
                ForEach(Array(treatments.enumerated()), id: \.element) { index, treatment in
                    if index > 0 {
                        RowDivider(inset: 62)
                    }
                    RoutineRow(treatment: treatment, isDone: done.contains(treatment)) {
                        routine.toggle(treatment, on: day)
                    }
                }
            }
            .card(padding: 0)
            .sensoryFeedback(.selection, trigger: count)
        }
    }

    // MARK: - Four weeks

    /// The last four weeks as a grid of days, oldest first: the fuller the day, the deeper
    /// its green.
    private var monthSection: some View {
        let days = RoutineLog.lastDays(28)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Last 4 weeks", icon: "square.grid.3x3")
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(days, id: \.self) { date in
                        let fraction = routine.log.fraction(on: date, daily: daily)
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(fraction > 0 ? Theme.brand.opacity(0.25 + 0.75 * fraction) : Theme.ink.opacity(0.06))
                            .aspectRatio(1.5, contentMode: .fit)
                            .overlay {
                                if Calendar.current.isDateInToday(date) {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(Theme.gold, lineWidth: 1.5)
                                }
                            }
                    }
                }
                HStack(spacing: 6) {
                    Text("Nothing ticked")
                    RoundedRectangle(cornerRadius: 3).fill(Theme.ink.opacity(0.06)).frame(width: 14, height: 10)
                    RoundedRectangle(cornerRadius: 3).fill(Theme.brand.opacity(0.5)).frame(width: 14, height: 10)
                    RoundedRectangle(cornerRadius: 3).fill(Theme.brand).frame(width: 14, height: 10)
                    Text("Everything daily")
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(Theme.inkSecondary)
            }
            .card(padding: 16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Last four weeks")
            .accessibilityValue("\(routine.log.completeDays(inLast: 28, daily: daily)) of 28 days complete")
        }
    }
}

/// The sheet for choosing which treatments make up the routine.
struct TreatmentsEditor: View {
    var onSave: (Set<Treatment>) -> Void

    @State private var treatments: Set<Treatment>

    init(treatments: Set<Treatment>, onSave: @escaping (Set<Treatment>) -> Void) {
        self.onSave = onSave
        _treatments = State(initialValue: treatments)
    }

    var body: some View {
        EditorSheet(title: "Your routine", onSave: { onSave(treatments) }) {
            Text("Choose everything you currently use.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 10) {
                ForEach(Treatment.allCases) { treatment in
                    OptionRow(
                        title: treatment.title,
                        subtitle: treatment.subtitle,
                        isSelected: treatments.contains(treatment),
                        style: .multiple
                    ) {
                        toggle(treatment)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: treatments)
    }

    private func toggle(_ treatment: Treatment) {
        if treatments.contains(treatment) {
            treatments.remove(treatment)
        } else if treatment == .nothing {
            treatments = [.nothing]
        } else {
            treatments.remove(.nothing)
            treatments.insert(treatment)
        }
    }
}

/// The frame every editing sheet shares: a title, Cancel and Save, and the page color.
struct EditorSheet<Content: View>: View {
    let title: String
    var canSave = true
    var onSave: () -> Void
    @ViewBuilder var content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    content
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
        .tint(Theme.brand)
    }
}

#if DEBUG
#Preview {
    RoutineView(profile: .sample, onUpdateProfile: { _ in })
        .environment(RoutineStore(defaults: nil))
}
#endif
