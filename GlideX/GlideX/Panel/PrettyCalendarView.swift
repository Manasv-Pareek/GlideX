import SwiftUI

/// A compact, custom month-grid calendar — a visually richer stand-in for
/// SwiftUI's native `.graphical` `DatePicker` (which renders as the plain
/// system-gray macOS mini calendar with no styling hooks). Used in the
/// quick-add bar's due-date popover.
struct PrettyCalendarView: View {
    @Binding var selection: Date
    @State private var displayedMonth: Date

    init(selection: Binding<Date>) {
        self._selection      = selection
        self._displayedMonth = State(initialValue: selection.wrappedValue)
    }

    private let calendar = Calendar.current
    private let columns  = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        VStack(spacing: 10) {
            header
            weekdayRow
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(monthDays, id: \.self) { date in
                    dayCell(date)
                }
            }
        }
        .onChange(of: selection) { _, newValue in
            guard !calendar.isDate(newValue, equalTo: displayedMonth, toGranularity: .month) else { return }
            withAnimation(.easeInOut(duration: 0.2)) { displayedMonth = newValue }
        }
    }

    // MARK: - Header

    private var monthTitle: String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: displayedMonth)
    }

    // Chevrons are pinned to fixed leading/trailing edges via ZStack rather than
    // sharing an HStack with the title. A flexible HStack lets a wide month
    // name (e.g. "September 2026") push the trailing button outside the
    // popover's hit-testable bounds — this layout can't do that.
    private var header: some View {
        ZStack {
            Text(monthTitle)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)

            HStack {
                monthStepper(systemImage: "chevron.left") { changeMonth(-1) }
                Spacer(minLength: 0)
                monthStepper(systemImage: "chevron.right") { changeMonth(1) }
            }
        }
    }

    private func monthStepper(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .background(Color.secondary.opacity(0.08), in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func changeMonth(_ delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        withAnimation(.easeInOut(duration: 0.2)) { displayedMonth = next }
    }

    // MARK: - Weekday Row

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(orderedWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var orderedWeekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let start   = calendar.firstWeekday - 1
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    // MARK: - Day Grid

    private var monthDays: [Date] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth) else { return [] }
        let lastDayOfMonth = calendar.date(byAdding: .day, value: -1, to: monthInterval.end) ?? monthInterval.end
        guard let firstWeek = calendar.dateInterval(of: .weekOfYear, for: monthInterval.start),
              let lastWeek  = calendar.dateInterval(of: .weekOfYear, for: lastDayOfMonth)
        else { return [] }

        var days: [Date] = []
        var day = firstWeek.start
        while day < lastWeek.end {
            days.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    private func dayCell(_ date: Date) -> some View {
        let inMonth    = calendar.isDate(date, equalTo: displayedMonth, toGranularity: .month)
        let isSelected = calendar.isDate(date, inSameDayAs: selection)
        let isToday    = calendar.isDateInToday(date)

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                selection      = mergeTimeOfDay(from: selection, onto: date)
                displayedMonth = date
            }
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 12, weight: isSelected || isToday ? .semibold : .regular))
                .foregroundStyle(
                    isSelected ? .white
                    : inMonth  ? .primary
                    : Color.secondary.opacity(0.35)
                )
                .frame(width: 26, height: 26)
                .background(Circle().fill(isSelected ? Color.accentColor : Color.clear))
                .overlay(
                    Circle().strokeBorder(
                        isToday && !isSelected ? Color.accentColor.opacity(0.6) : .clear,
                        lineWidth: 1.3
                    )
                )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func mergeTimeOfDay(from source: Date, onto day: Date) -> Date {
        let time  = calendar.dateComponents([.hour, .minute, .second], from: source)
        var comps = calendar.dateComponents([.year, .month, .day], from: day)
        comps.hour = time.hour; comps.minute = time.minute; comps.second = time.second
        return calendar.date(from: comps) ?? day
    }
}
