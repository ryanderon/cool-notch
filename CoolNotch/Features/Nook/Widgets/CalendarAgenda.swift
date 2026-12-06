import SwiftUI

/// The calendar with room to spare (the Calendar tab): a whole month on the left, the chosen day's
/// events on the right. Other months are read from the calendar store when they are shown, never ahead.
struct CalendarAgenda: View {
    /// A seven-column month plus a readable event column.
    static let narrowestWidth: CGFloat = 380

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let content: CalendarContent
    /// Nil follows the current month, so a panel left open past midnight on the 31st moves on.
    @State private var shownMonth: Date?
    /// Nil follows today.
    @State private var chosenDay: Date?
    @State private var monthEvents: [CalendarEventItem] = []

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: Date()) }
    private var grid: CalendarMonthGrid { CalendarMonthGrid(containing: shownMonth ?? today, calendar: calendar) }
    private var selectedDay: Date { chosenDay ?? today }

    var body: some View {
        let grid = grid
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                MonthHeader(month: grid.month, showsToday: shownMonth != nil, step: step, returnToToday: returnToToday)
                MonthGridView(
                    grid: grid, today: today, selectedDay: selectedDay, busyDays: busyDays, select: select
                )
            }
            .frame(width: MonthGridView.width)
            Rectangle().fill(theme.line).frame(width: 1)
            dayColumn
        }
        .padding(.horizontal, LofiMetric.gap + 2)
        .padding(.vertical, 4)
        .task(id: query(for: grid)) { loadEvents(of: grid) }
    }

    @ViewBuilder
    private var dayColumn: some View {
        if case .events = content {
            DayAgenda(
                day: CalendarDay(
                    date: selectedDay,
                    events: CalendarEventRules.events(monthEvents, on: selectedDay, calendar: calendar)
                ),
                now: Date()
            )
        } else {
            CalendarAccessMessage(content: content)
        }
    }

    private var busyDays: Set<Date> {
        Set(monthEvents.map { calendar.startOfDay(for: $0.startDate) })
    }

    /// Reloading follows the month on screen, the user's calendar filters, and the store itself:
    /// `calendar.events` changes whenever EventKit reports an edit.
    private func query(for grid: CalendarMonthGrid) -> MonthQuery {
        MonthQuery(
            month: grid.month,
            options: CalendarFilterOptions(nook: model.settings.nook),
            storeRevision: model.calendar.events,
            hasAccess: model.calendar.access == .granted
        )
    }

    private func loadEvents(of grid: CalendarMonthGrid) {
        monthEvents = CalendarEventRules.monthEvents(
            model.calendar.events(in: grid.interval(in: calendar)),
            options: CalendarFilterOptions(nook: model.settings.nook),
            calendar: calendar
        )
    }

    /// Another month opens on its first day, or on today when it is the current month.
    private func step(byMonths count: Int) {
        let target = grid.monthStart(offsetBy: count, in: calendar)
        let isCurrentMonth = calendar.isDate(target, equalTo: today, toGranularity: .month)
        withAnimation(reduceMotion ? .smooth(duration: 0.2) : .notchTab) {
            shownMonth = isCurrentMonth ? nil : target
            chosenDay = isCurrentMonth ? nil : target
        }
    }

    private func returnToToday() {
        withAnimation(reduceMotion ? .smooth(duration: 0.2) : .notchTab) {
            shownMonth = nil
            chosenDay = nil
        }
    }

    /// The highlight slides to the day and its events come up, in one spring.
    private func select(_ day: Date) {
        withAnimation(reduceMotion ? .smooth(duration: 0.2) : .notchTab) {
            chosenDay = calendar.isDate(day, inSameDayAs: today) ? nil : day
        }
    }
}

private struct MonthQuery: Equatable {
    let month: Date
    let options: CalendarFilterOptions
    let storeRevision: [CalendarEventItem]
    let hasAccess: Bool
}

/// "November 2026" with arrows to the neighbouring months; "Today" appears once you have left this month.
private struct MonthHeader: View {
    @Environment(\.lofi) private var theme
    let month: Date
    let showsToday: Bool
    let step: (Int) -> Void
    let returnToToday: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(LofiFont.label(13, weight: .semibold))
                .foregroundStyle(theme.text)
                .lineLimit(1)
                .contentTransition(.numericText())
            Spacer(minLength: 4)
            if showsToday {
                Button("Today", action: returnToToday)
                    .buttonStyle(MonthTodayButtonStyle())
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
            Button { step(-1) } label: { Image(systemName: "chevron.left") }
                .help("Previous Month")
                .accessibilityLabel("Previous Month")
            Button { step(1) } label: { Image(systemName: "chevron.right") }
                .help("Next Month")
                .accessibilityLabel("Next Month")
        }
        .buttonStyle(NotchGhostButtonStyle(size: 20))
        .frame(height: 20)
    }
}

private struct MonthTodayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .accent) {
            configuration.label
                .font(LofiFont.label(11, weight: .semibold))
                .padding(.horizontal, 7)
                .frame(height: 18)
        }
    }
}

/// Weekday letters, then one row per week. Rows share the height left over, so a five-week month
/// breathes a little more than a six-week one.
private struct MonthGridView: View {
    static let cellWidth: CGFloat = 26
    static let width = cellWidth * 7

    @Environment(\.lofi) private var theme
    let grid: CalendarMonthGrid
    let today: Date
    let selectedDay: Date
    let busyDays: Set<Date>
    let select: (Date) -> Void
    @Namespace private var selection

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array(grid.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(LofiFont.label(10))
                        .foregroundStyle(theme.muted)
                        .frame(width: Self.cellWidth, height: 13)
                }
            }
            .accessibilityHidden(true)
            ForEach(Array(grid.weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        cell(for: day).frame(width: Self.cellWidth).frame(maxHeight: .infinity)
                    }
                }
            }
        }
        .id(grid.month)
        .transition(.opacity)
    }

    @ViewBuilder
    private func cell(for day: Date?) -> some View {
        if let day {
            MonthDayCell(
                day: day,
                isToday: day == today,
                isSelected: Calendar.current.isDate(day, inSameDayAs: selectedDay),
                isBusy: busyDays.contains(day),
                selection: selection
            ) { select(day) }
        } else {
            Color.clear
        }
    }
}

/// One day: its number, a dot when it has events, the accent when it is today, and the sliding
/// highlight when it is the chosen day.
private struct MonthDayCell: View {
    @Environment(\.lofi) private var theme
    let day: Date
    let isToday: Bool
    let isSelected: Bool
    let isBusy: Bool
    let selection: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(day.formatted(.dateTime.day()))
                .font(LofiFont.counter(11, weight: isToday || isSelected ? .semibold : .regular))
                .foregroundStyle(isToday ? theme.accent : theme.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    Circle()
                        .fill(isBusy ? theme.accent : theme.accent.opacity(0))
                        .frame(width: 3, height: 3)
                }
        }
        .buttonStyle(MonthDayButtonStyle())
        .background {
            if isSelected {
                SelectionWash().matchedGeometryEffect(id: "day", in: selection)
            }
        }
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(isBusy ? "Has events" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct MonthDayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlFace(isPressed: configuration.isPressed, tone: .ghost) { configuration.label }
    }
}

/// One day's events, or a line saying the day is free.
private struct DayAgenda: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let day: CalendarDay
    let now: Date

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            HStack(spacing: 4) {
                WidgetTitle(text: day.title)
                WidgetCount(value: day.events.count)
            }
            .frame(height: WidgetRhythm.titleRowHeight)
            Group {
                if day.events.isEmpty {
                    WidgetCaption(text: emptyMessage)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(day.events) { CalendarEventRow(event: $0, now: now) }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            .id(day.date)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 6)))
        }
    }

    private var emptyMessage: String {
        Calendar.current.isDateInToday(day.date) ? "Nothing for today" : "Nothing planned"
    }
}
