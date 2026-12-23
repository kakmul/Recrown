import SwiftUI

/// The streak, on a sheet from the bottom: how many days in a row the daily routine was
/// ticked off, and the last seven days with a check on each one that was complete. It comes
/// up from the flame on Home, and by itself when a tick makes the streak longer.
struct StreakSheet: View {
    let log: RoutineLog
    /// The treatments a day is measured against.
    let daily: [Treatment]

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 440
    @State private var appeared = false

    private var calendar: Calendar { .current }

    var body: some View {
        let today = calendar.startOfDay(for: .now)
        let streak = log.streak(daily: daily)
        let doneToday = log.isComplete(on: today, daily: daily)
        let days = RoutineLog.lastDays(7)
        let complete = days.filter { log.isComplete(on: $0, daily: daily) }

        VStack(spacing: 0) {
            Image(systemName: "flame.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(streak > 0 ? Theme.gold : Theme.inkTertiary)
                .symbolEffect(.bounce, value: appeared)
                .frame(width: 96, height: 96)
                .background((streak > 0 ? Theme.gold : Theme.ink).opacity(streak > 0 ? 0.14 : 0.06), in: Circle())
                .accessibilityHidden(true)

            Text(streak == 1 ? "1-day streak" : "\(streak)-day streak")
                .font(.serif(.largeTitle))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)

            Text(Self.note(streak: streak, doneToday: doneToday))
                .font(.subheadline)
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            HStack(spacing: 0) {
                ForEach(days, id: \.self) { date in
                    let isToday = date == today
                    VStack(spacing: 8) {
                        Text(date.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 12, weight: isToday ? .bold : .semibold))
                            .foregroundStyle(isToday ? Theme.ink : Theme.inkTertiary)
                        CheckCircle(isOn: appeared && complete.contains(date), size: 32)
                        Circle()
                            .fill(isToday ? Theme.gold : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .card(padding: 16)
            .padding(.top, 22)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Last 7 days")
            .accessibilityValue("\(complete.count) of 7 complete")

            Button("Done") {
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 22)
        }
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, 34)
        .padding(.bottom, 16)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { measured in
            height = measured
        }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.bg)
        .onAppear { appeared = true }
    }

    /// What it takes to start the streak or keep it going. A day counts once every daily
    /// treatment is ticked off.
    static func note(streak: Int, doneToday: Bool) -> String {
        if doneToday {
            return "Today is done. Come back tomorrow to keep it going."
        }
        return streak > 0
            ? "Tick off everything in your daily routine today to keep it going."
            : "Tick off everything in your daily routine today to start a streak."
    }
}

#if DEBUG
#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            StreakSheet(log: ScanSamples.routineLog(), daily: UserProfile.sample.dailyTreatments)
        }
}
#endif
