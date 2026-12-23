import SwiftUI

/// The Routine tab: the treatments the person uses, ticked off day by day, and under them
/// the care guide: what labels and dermatology guidance say about washing and about each
/// treatment, and where people usually start.
struct RoutineView: View {
    let profile: UserProfile
    var onUpdateProfile: (UserProfile) -> Void

    @Environment(MainModel.self) private var main
    @Environment(RoutineStore.self) private var routine
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var editsRoutine = false
    @State private var appeared = false

    /// What there is to tick off, day by day.
    private var plan: RoutinePlan { RoutinePlan(profile: profile) }
    /// The list of the picked day: the everyday items, and washing when it is due that day.
    private var daily: [Treatment] { plan.items(on: day, log: routine.log) }
    /// What is logged on the days it is done. Washing is here on the days it isn't due.
    private var occasional: [Treatment] {
        let daily = daily
        return profile.occasionalTreatments.filter { !daily.contains($0) }
    }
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

                    CareGuideSection(profile: profile, onUpdateProfile: onUpdateProfile)
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.12)
                } else {
                    WeekDatePicker(day: $day, log: routine.log, plan: plan)
                        .padding(.top, 18)
                        .reveal(appeared, delay: 0.06)

                    TreatmentHeatmapCard(
                        log: routine.log,
                        plan: plan,
                        start: routine.log.firstDay() ?? .now,
                        selected: day
                    ) { picked in
                        day = picked
                    }
                    .padding(.top, 16)
                    .reveal(appeared, delay: 0.1)

                    if !daily.isEmpty {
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

                    CareGuideSection(profile: profile, onUpdateProfile: onUpdateProfile)
                        .padding(.top, 26)
                        .reveal(appeared, delay: 0.3)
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

    // MARK: - Checklist

    private func checklist(title: String, icon: String, treatments: [Treatment]) -> some View {
        let done = routine.log.done(on: day)
        let count = treatments.filter(done.contains).count
        let wash = WashPlan(profile: profile)
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, icon: icon)
            VStack(spacing: 0) {
                ForEach(Array(treatments.enumerated()), id: \.element) { index, treatment in
                    if index > 0 {
                        RowDivider(inset: 62)
                    }
                    RoutineRow(
                        treatment: treatment,
                        isDone: done.contains(treatment),
                        detail: treatment == .wash ? wash.detail(on: day, log: routine.log) : nil
                    ) {
                        main.toggle(treatment, on: day, in: routine, plan: plan)
                    }
                }
            }
            .card(padding: 0)
            .sensoryFeedback(.selection, trigger: count)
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
            options(Treatment.asked)
            Text("Everyday care to tick off with it.")
                .font(.callout)
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
            options(Treatment.allCases.filter(\.isCare))
        }
        .sensoryFeedback(.selection, trigger: treatments)
    }

    private func options(_ list: [Treatment]) -> some View {
        VStack(spacing: 10) {
            ForEach(list) { treatment in
                OptionRow(
                    title: treatment.title,
                    subtitle: treatment.subtitle,
                    isSelected: treatments.contains(treatment),
                    style: .multiple
                ) {
                    treatments = Self.toggling(treatment, in: treatments)
                }
            }
        }
    }

    /// "Nothing yet" and the treatments rule each other out. The care items stand apart:
    /// someone who uses nothing against hair loss still washes their hair.
    static func toggling(_ treatment: Treatment, in treatments: Set<Treatment>) -> Set<Treatment> {
        var changed = treatments
        if changed.contains(treatment) {
            changed.remove(treatment)
        } else if treatment == .nothing {
            changed = changed.filter(\.isCare).union([.nothing])
        } else {
            if !treatment.isCare {
                changed.remove(.nothing)
            }
            changed.insert(treatment)
        }
        return changed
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
        .environment(MainModel())
        .environment(RoutineStore(defaults: nil))
}
#endif
