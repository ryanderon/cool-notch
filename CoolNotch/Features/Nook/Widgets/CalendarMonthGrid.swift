import Foundation

/// One month laid out as weeks, the way a wall calendar shows it. Pure, so the layout of any month in
/// any calendar is testable.
struct CalendarMonthGrid: Equatable {
    private static let daysPerWeek = 7

    /// The first day of the month.
    let month: Date
    /// Row by row; nil is a blank cell before the 1st or after the last day.
    let weeks: [[Date?]]
    /// One-letter weekday names, starting on the calendar's first weekday.
    let weekdaySymbols: [String]

    init(containing date: Date, calendar: Calendar) {
        let start = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count ?? 0
        let leadingBlanks = (calendar.component(.weekday, from: start) - calendar.firstWeekday + Self.daysPerWeek)
            % Self.daysPerWeek
        var cells = [Date?](repeating: nil, count: leadingBlanks)
        cells += (0..<dayCount).map { calendar.date(byAdding: .day, value: $0, to: start) }
        cells += [Date?](repeating: nil, count: (Self.daysPerWeek - cells.count % Self.daysPerWeek) % Self.daysPerWeek)
        month = start
        weeks = stride(from: 0, to: cells.count, by: Self.daysPerWeek).map { Array(cells[$0..<$0 + Self.daysPerWeek]) }
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let firstIndex = calendar.firstWeekday - 1
        weekdaySymbols = Array(symbols[firstIndex...] + symbols[..<firstIndex])
    }

    /// From the 1st up to, not including, the 1st of the next month.
    func interval(in calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .month, for: month) ?? DateInterval(start: month, duration: 0)
    }

    func contains(_ day: Date, in calendar: Calendar) -> Bool {
        calendar.isDate(day, equalTo: month, toGranularity: .month)
    }

    /// The first day of the month `count` months away; negative goes back.
    func monthStart(offsetBy count: Int, in calendar: Calendar) -> Date {
        calendar.date(byAdding: .month, value: count, to: month) ?? month
    }
}
