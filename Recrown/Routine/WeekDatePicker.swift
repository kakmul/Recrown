import SwiftUI

/// The day the routine shows, picked from the week it is in: seven days, each in a ring
/// that fills with what was ticked off, and a calendar at the end for any earlier day.
/// Days still to come can't be picked.
struct WeekDatePicker: View {
    @Binding var day: Date
    let log: RoutineLog
    /// What a day is measured against.
    let plan: RoutinePlan

    @State private var picksDate = false

    private var calendar: Calendar { .current }

    /// The week the picked day is in, from the calendar's first weekday.
    private var week: [Date] {
        let first = HeatmapWindow.weekStart(of: day, calendar: calendar)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    var body: some View {
        let today = calendar.startOfDay(for: .now)
        HStack(spacing: 0) {
            ForEach(week, id: \.self) { date in
                // Nil on a day with nothing on its list: that day is only logged or not.
                let fraction = log.fraction(on: date, plan: plan)
                DayCell(
                    date: date,
                    isSelected: calendar.isDate(date, inSameDayAs: day),
                    isToday: date == today,
                    isFuture: date > today,
                    fraction: fraction ?? 0,
                    isLogged: !log.done(on: date).isEmpty,
                    hasDaily: fraction != nil
                ) {
                    day = date
                }
                .frame(maxWidth: .infinity)
            }
            Button {
                picksDate = true
            } label: {
                VStack(spacing: 6) {
                    // Keeps the calendar on the line of the rings.
                    Text("M")
                        .font(.system(size: 11, weight: .semibold))
                        .hidden()
                    Image(systemName: "calendar")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 36, height: 36)
                        .background(Theme.ink.opacity(0.06), in: Circle())
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Pick a date")
        }
        .animation(.snappy(duration: 0.2), value: day)
        .sensoryFeedback(.selection, trigger: day)
        .sheet(isPresented: $picksDate) {
            DatePickerSheet(day: $day)
        }
    }
}

private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let isFuture: Bool
    let fraction: Double
    let isLogged: Bool
    let hasDaily: Bool
    var onPick: () -> Void

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 6) {
                Text(date.formatted(.dateTime.weekday(.narrow)))
                    .font(.system(size: 11, weight: isSelected || isToday ? .bold : .semibold))
                    .foregroundStyle(isFuture ? Theme.inkTertiary.opacity(0.6) : isSelected || isToday ? Theme.ink : Theme.inkTertiary)
                ZStack {
                    ring
                    if isSelected {
                        Circle()
                            .fill(Theme.ink)
                            .padding(5)
                    }
                    Text(date.formatted(.dateTime.day()))
                        .font(.system(size: 13, weight: isSelected || isToday ? .bold : .medium, design: .rounded))
                        .foregroundStyle(isSelected ? Theme.bg : isFuture ? Theme.inkTertiary.opacity(0.6) : Theme.ink)
                }
                .frame(width: 36, height: 36)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(value)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    /// The day's ring: its color and how far round it goes say how much was ticked off.
    /// A past day with nothing ticked off gets a dashed red ring, a day still to come a
    /// faint one.
    @ViewBuilder
    private var ring: some View {
        if isFuture {
            Circle()
                .strokeBorder(Theme.stroke.opacity(0.6), lineWidth: 1.5)
                .padding(1)
        } else if !hasDaily {
            ProgressRing(value: isLogged ? 1 : 0, lineWidth: 2.5, color: RoutineHeat.color(for: 1))
        } else if fraction == 0, !isToday {
            Circle()
                .strokeBorder(
                    RoutineHeat.color(for: 0).opacity(0.75),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 5])
                )
                .padding(1)
        } else {
            ProgressRing(value: fraction, lineWidth: 2.5, color: RoutineHeat.color(for: fraction))
        }
    }

    private var value: String {
        if isFuture { return "Not here yet" }
        if !hasDaily { return isLogged ? "Something logged" : "Nothing logged" }
        return "\(Int((fraction * 100).rounded())) percent done"
    }
}

/// The calendar for a day outside the week: any day up to today.
private struct DatePickerSheet: View {
    @Binding var day: Date
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Date

    init(day: Binding<Date>) {
        _day = day
        _picked = State(initialValue: day.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            DatePicker("Day", selection: $picked, in: ...Date.now, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(Theme.brand)
                .padding(.horizontal, 12)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Theme.bg.ignoresSafeArea())
                .navigationTitle("Pick a day")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Today") {
                            day = Calendar.current.startOfDay(for: .now)
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            day = Calendar.current.startOfDay(for: picked)
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
        }
        .tint(Theme.brand)
        .presentationDetents([.height(500)])
        .presentationDragIndicator(.visible)
    }
}
