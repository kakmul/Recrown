import SwiftUI

/// The Routine tab: the treatments the person uses, ticked off day by day. It keeps a
/// record of what they tapped and nothing more: it gives no advice on what to use or how.
struct RoutineView: View {
    let profile: UserProfile
    var onUpdateProfile: (UserProfile) -> Void

    @Environment(MainModel.self) private var main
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
                    WeekDatePicker(day: $day, log: routine.log, daily: daily)
                        .padding(.top, 18)
                        .reveal(appeared, delay: 0.06)

                    TreatmentHeatmapCard(
                        log: routine.log,
                        daily: daily,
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
                        main.toggle(treatment, on: day, in: routine, daily: daily)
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
        .environment(MainModel())
        .environment(RoutineStore(defaults: nil))
}
#endif
