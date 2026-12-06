import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct CalendarMonthGridTests {
    private func calendar(firstWeekday: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    @Test func aMonthStartingOnTheFirstWeekdayHasNoLeadingBlanks() {
        let sundayFirst = calendar(firstWeekday: 1)
        let grid = CalendarMonthGrid(containing: date(2026, 11, 30, in: sundayFirst), calendar: sundayFirst)

        #expect(grid.month == date(2026, 11, 1, in: sundayFirst))
        #expect(grid.weeks.count == 5)
        #expect(grid.weeks[0][0] == date(2026, 11, 1, in: sundayFirst))
        #expect(grid.weeks[4][1] == date(2026, 11, 30, in: sundayFirst))
        #expect(grid.weeks[4][2...].allSatisfy { $0 == nil })
    }

    @Test func aMondayFirstCalendarPushesASundayStartToTheEndOfTheFirstRow() {
        let mondayFirst = calendar(firstWeekday: 2)
        let grid = CalendarMonthGrid(containing: date(2026, 11, 15, in: mondayFirst), calendar: mondayFirst)

        #expect(grid.weeks.count == 6)
        #expect(grid.weeks[0][..<6].allSatisfy { $0 == nil })
        #expect(grid.weeks[0][6] == date(2026, 11, 1, in: mondayFirst))
        #expect(grid.weekdaySymbols == ["M", "T", "W", "T", "F", "S", "S"])
    }

    @Test func aTwentyEightDayMonthCanFillExactlyFourRows() {
        let sundayFirst = calendar(firstWeekday: 1)
        let grid = CalendarMonthGrid(containing: date(2026, 2, 10, in: sundayFirst), calendar: sundayFirst)

        #expect(grid.weeks.count == 4)
        #expect(grid.weeks.joined().allSatisfy { $0 != nil })
    }

    @Test func everyRowHasSevenCellsAndEveryDayAppearsOnce() {
        let mondayFirst = calendar(firstWeekday: 2)
        for month in 1...12 {
            let grid = CalendarMonthGrid(containing: date(2027, month, 1, in: mondayFirst), calendar: mondayFirst)
            let days = grid.weeks.joined().compactMap { $0 }
            #expect(grid.weeks.allSatisfy { $0.count == 7 })
            #expect(days.count == mondayFirst.range(of: .day, in: .month, for: grid.month)?.count)
            #expect(days == days.sorted())
        }
    }

    @Test func steppingMonthsCrossesTheYear() {
        let sundayFirst = calendar(firstWeekday: 1)
        let december = CalendarMonthGrid(containing: date(2026, 12, 25, in: sundayFirst), calendar: sundayFirst)

        #expect(december.monthStart(offsetBy: 1, in: sundayFirst) == date(2027, 1, 1, in: sundayFirst))
        #expect(december.monthStart(offsetBy: -1, in: sundayFirst) == date(2026, 11, 1, in: sundayFirst))
        #expect(december.contains(date(2026, 12, 31, in: sundayFirst), in: sundayFirst))
        #expect(!december.contains(date(2027, 1, 1, in: sundayFirst), in: sundayFirst))
    }
}
