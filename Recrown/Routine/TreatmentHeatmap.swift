import SwiftUI

/// The colors a day of the routine is drawn in: gray for a day with no record, then red
/// through orange to green by how much of the day's treatments was ticked off.
enum RoutineHeat {
    /// A day with no record: today before anything is ticked off, or a day nothing can
    /// be said about.
    static var none: Color { Theme.ink.opacity(0.11) }
    /// A day that isn't part of the record: before it began, or still to come.
    static var outside: Color { Theme.ink.opacity(0.04) }

    private static let stops: [(at: Double, red: Double, green: Double, blue: Double)] = [
        (0.0, 0.80, 0.33, 0.27),
        (0.5, 0.87, 0.63, 0.25),
        (0.8, 0.62, 0.76, 0.36),
        (1.0, 0.24, 0.60, 0.36),
    ]

    /// The color for the share of a day's treatments that was ticked off: red at none of
    /// them, green at all of them.
    static func color(for fraction: Double) -> Color {
        let value = min(max(fraction, 0), 1)
        let upper = stops.firstIndex { $0.at >= value } ?? stops.count - 1
        guard upper > 0 else {
            return Color(red: stops[0].red, green: stops[0].green, blue: stops[0].blue)
        }
        let low = stops[upper - 1]
        let high = stops[upper]
        let mix = (value - low.at) / (high.at - low.at)
        return Color(
            red: low.red + (high.red - low.red) * mix,
            green: low.green + (high.green - low.green) * mix,
            blue: low.blue + (high.blue - low.blue) * mix
        )
    }

    /// The colors the legend shows, from nothing to everything.
    static var legend: [Color] {
        [0, 0.5, 0.8, 1].map(color(for:))
    }
}

/// Which days a heatmap shows: whole weeks side by side, starting with the week tracking
/// began in, so the map fills up from the left. Once tracking has run longer than the map
/// is wide, it shows the newest weeks and ends with the current one.
nonisolated struct HeatmapWindow: Equatable, Sendable {
    nonisolated enum Place: Sendable {
        /// Before tracking began.
        case before
        case tracked
        /// Still to come.
        case future
    }

    /// The first day of the first week shown.
    let firstDay: Date
    let weeks: Int
    /// The day tracking began.
    let start: Date
    let today: Date
    let calendar: Calendar

    init(start: Date, today: Date = .now, weeks: Int = 26, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: today)
        let start = min(calendar.startOfDay(for: start), today)
        let newest = Self.weekStart(of: today, calendar: calendar)
        let earliest = calendar.date(byAdding: .day, value: -7 * (max(weeks, 1) - 1), to: newest) ?? newest
        self.firstDay = max(Self.weekStart(of: start, calendar: calendar), earliest)
        self.weeks = max(weeks, 1)
        self.start = start
        self.today = today
        self.calendar = calendar
    }

    static func weekStart(of date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let back = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -back, to: day) ?? day
    }

    /// The day in a column (a week) and a row (a day of that week), both counted from 0.
    func date(column: Int, row: Int) -> Date? {
        guard (0..<weeks).contains(column), (0..<7).contains(row) else { return nil }
        return calendar.date(byAdding: .day, value: column * 7 + row, to: firstDay)
    }

    func place(of date: Date) -> Place {
        let day = calendar.startOfDay(for: date)
        if day < start { return .before }
        return day > today ? .future : .tracked
    }

    /// A month's name and the column it stands over.
    nonisolated struct MonthLabel: Identifiable, Equatable, Sendable {
        let column: Int
        let month: Date
        var id: Int { column }
    }

    /// The columns that get a month's name over them: each one a month begins in, and the
    /// first column unless a month begins right after it and its name would be run into.
    func monthLabels() -> [MonthLabel] {
        var labels: [MonthLabel] = []
        for column in 0..<weeks {
            for row in 0..<7 {
                guard let date = date(column: column, row: row),
                      calendar.component(.day, from: date) == 1 else { continue }
                labels.append(MonthLabel(column: column, month: date))
            }
        }
        if labels.first.map({ $0.column > 2 }) ?? true {
            labels.insert(MonthLabel(column: 0, month: firstDay), at: 0)
        }
        return labels
    }
}

/// The routine as a map of days, a column per week. A day is red when nothing of it was
/// ticked off, orange when part of it was and green when all of it was. Gray is a day
/// with no record: before the first tick, still to come, or today while it is untouched.
/// Tapping a day that is part of the record picks it.
struct TreatmentHeatmap: View {
    let log: RoutineLog
    /// What a day is measured against. With nothing on any day's list there is nothing a
    /// day can fall short of: a day with something logged is green and every other day gray.
    let plan: RoutinePlan
    /// The first day of the record.
    let start: Date
    var selected: Date?
    var weeks = 26
    var onSelect: ((Date) -> Void)?

    /// How wide the gap between two days is, as a share of a day's square.
    private static let gap: CGFloat = 0.24

    private struct Cell {
        var column: Int
        var row: Int
        var color: Color
        var isToday: Bool
        var isSelected: Bool
    }

    private var window: HeatmapWindow {
        HeatmapWindow(start: start, weeks: weeks)
    }

    private func color(of date: Date, in window: HeatmapWindow) -> Color {
        guard window.place(of: date) == .tracked else { return RoutineHeat.outside }
        if plan.isEmpty {
            return log.done(on: date).isEmpty ? RoutineHeat.none : RoutineHeat.color(for: 1)
        }
        // A day with nothing on its list has nothing to fall short of.
        guard let fraction = log.fraction(on: date, plan: plan) else { return RoutineHeat.none }
        // Today isn't over, so an untouched today is not a missed day yet.
        if fraction == 0, date == window.today { return RoutineHeat.none }
        return RoutineHeat.color(for: fraction)
    }

    private func cells(in window: HeatmapWindow) -> [Cell] {
        var cells: [Cell] = []
        for column in 0..<window.weeks {
            for row in 0..<7 {
                guard let date = window.date(column: column, row: row) else { continue }
                cells.append(Cell(
                    column: column,
                    row: row,
                    color: color(of: date, in: window),
                    isToday: date == window.today,
                    isSelected: selected.map { window.calendar.isDate($0, inSameDayAs: date) } ?? false
                ))
            }
        }
        return cells
    }

    var body: some View {
        let window = self.window
        let cells = self.cells(in: window)
        let units = CGFloat(window.weeks) + Self.gap * CGFloat(window.weeks - 1)
        let todayColor = Theme.ink
        let selectedColor = Theme.gold

        VStack(alignment: .leading, spacing: 6) {
            // The months, each over the week it begins in.
            GeometryReader { geo in
                let step = geo.size.width / units * (1 + Self.gap)
                ForEach(window.monthLabels()) { label in
                    Text(label.month.formatted(.dateTime.month(.abbreviated)))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize()
                        .offset(x: CGFloat(label.column) * step)
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)

            GeometryReader { geo in
                let unit = geo.size.width / units
                let step = unit * (1 + Self.gap)
                Canvas { context, _ in
                    for cell in cells {
                        let rect = CGRect(
                            x: CGFloat(cell.column) * step,
                            y: CGFloat(cell.row) * step,
                            width: unit,
                            height: unit
                        )
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: unit * 0.28, style: .continuous),
                            with: .color(cell.color)
                        )
                        if cell.isToday || cell.isSelected {
                            context.stroke(
                                Path(roundedRect: rect.insetBy(dx: -0.5, dy: -0.5), cornerRadius: unit * 0.3, style: .continuous),
                                with: .color(cell.isSelected && !cell.isToday ? selectedColor : todayColor),
                                lineWidth: 1.5
                            )
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        guard let onSelect, step > 0 else { return }
                        let column = Int(value.location.x / step)
                        let row = Int(value.location.y / step)
                        guard let date = window.date(column: column, row: row),
                              window.place(of: date) == .tracked else { return }
                        onSelect(date)
                    },
                    including: onSelect == nil ? .none : .all
                )
            }
            .aspectRatio(units / (7 + Self.gap * 6), contentMode: .fit)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Treatment heatmap since \(window.start.formatted(date: .abbreviated, time: .omitted))")
        .accessibilityValue(summary)
    }

    private var summary: String {
        guard !plan.isEmpty else { return "" }
        return "\(log.completeDays(inLast: 28, plan: plan)) of the last 28 days complete"
    }
}

/// The heatmap in its card, with the streak over it and what the colors mean under it.
struct TreatmentHeatmapCard: View {
    let log: RoutineLog
    let plan: RoutinePlan
    let start: Date
    var selected: Date?
    var onSelect: ((Date) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !plan.isEmpty {
                let streak = log.streak(plan: plan)
                let month = log.completeDays(inLast: 28, plan: plan)
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(streak > 0 ? Theme.gold : Theme.inkTertiary)
                        .accessibilityHidden(true)
                    Text(streak == 1 ? "1-day streak" : "\(streak)-day streak")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                    Spacer(minLength: 8)
                    Text("\(month) of the last 28 days")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)
            }

            TreatmentHeatmap(log: log, plan: plan, start: start, selected: selected, onSelect: onSelect)

            HStack(spacing: 5) {
                Text("Since \(start.formatted(.dateTime.month(.abbreviated).day()))")
                Spacer(minLength: 8)
                Text(plan.isEmpty ? "Nothing" : "None")
                // With nothing to do daily, a day is either logged or it isn't.
                let colors = plan.isEmpty ? [RoutineHeat.none, RoutineHeat.color(for: 1)] : RoutineHeat.legend
                ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                    swatch(color)
                }
                Text(plan.isEmpty ? "Logged" : "All")
            }
            .font(.caption)
            .foregroundStyle(Theme.inkSecondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(plan.isEmpty
                ? "Green: something logged. Gray: nothing logged."
                : "Red: nothing ticked off. Orange: part of the day. Green: everything. Gray: no record.")
        }
        .card(padding: 16)
        .animation(.snappy(duration: 0.22), value: log)
    }

    private func swatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color)
            .frame(width: 11, height: 11)
    }
}
