import SwiftUI

/// What the calendar has to show: the reason it has no events yet, or the events.
enum CalendarContent {
    case checkingAccess
    case accessDenied
    case events([CalendarEventItem])
}

/// Upcoming events. In the nook it is a list grouped by day; alone on the Calendar tab, where it is much
/// wider, it becomes a month with the chosen day's events beside it.
struct CalendarWidget: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let content = content
        ViewThatFits(in: .horizontal) {
            CalendarAgenda(content: content)
                .frame(minWidth: CalendarAgenda.narrowestWidth)
            CalendarList(content: content, daysAhead: model.settings.nook.daysAhead)
        }
    }

    private var content: CalendarContent {
        switch model.calendar.access {
        case .unknown: .checkingAccess
        case .denied: .accessDenied
        case .granted: .events(visibleEvents)
        }
    }

    private var visibleEvents: [CalendarEventItem] {
        CalendarEventRules.visibleEvents(
            model.calendar.events,
            now: Date(),
            options: CalendarFilterOptions(nook: model.settings.nook),
            calendar: .current
        )
    }
}

/// Shown in place of events while the calendar cannot be read. Names the cause and offers the fix.
struct CalendarAccessMessage: View {
    let content: CalendarContent

    var body: some View {
        switch content {
        case .checkingAccess, .events:
            WidgetMessage(systemImage: "calendar", message: "Checking calendar access...")
        case .accessDenied:
            WidgetMessage(
                systemImage: "calendar.badge.exclamationmark",
                message: "Calendar access is off",
                actionTitle: "Open Settings",
                action: { NSWorkspace.shared.openPrivacySettings(.calendars) }
            )
        }
    }
}

private struct CalendarList: View {
    let content: CalendarContent
    let daysAhead: Int

    var body: some View {
        VStack(spacing: LofiMetric.gap) {
            WidgetTitle(text: Date().formatted(.dateTime.weekday(.wide).month().day()))
                .frame(height: WidgetRhythm.titleRowHeight)
            if case .events(let events) = content {
                EventList(days: days(grouping: events), daysAhead: daysAhead)
            } else {
                CalendarAccessMessage(content: content)
            }
        }
    }

    private func days(grouping events: [CalendarEventItem]) -> [CalendarDay] {
        let byDay = Dictionary(grouping: events) { Calendar.current.startOfDay(for: $0.startDate) }
        return byDay.keys.sorted().map { CalendarDay(date: $0, events: byDay[$0] ?? []) }
    }
}

struct CalendarDay: Identifiable {
    let date: Date
    let events: [CalendarEventItem]

    var id: Date { date }

    /// "Today" and its neighbours by name, any other day by its date.
    var title: String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

private struct EventList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let days: [CalendarDay]
    let daysAhead: Int

    var body: some View {
        if days.isEmpty {
            WidgetMessage(
                systemImage: "calendar",
                message: CalendarEventRules.emptyMessage(daysAhead: daysAhead),
                actionTitle: "Change Range",
                action: { model.openSettings(showing: .nook) }
            )
        } else {
            let now = Date()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(days) { day in
                        Text(day.title)
                            .font(LofiFont.label(11, weight: .semibold))
                            .foregroundStyle(theme.muted)
                            .padding(.top, 2)
                        ForEach(day.events) { CalendarEventRow(event: $0, now: now) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
        }
    }
}

/// One event: its calendar's color, its title, and when it starts. The row lights up under the pointer
/// and its tooltip gives the full title and the time it runs.
struct CalendarEventRow: View {
    @Environment(\.lofi) private var theme
    let event: CalendarEventItem
    let now: Date
    @State private var isHovering = false

    var body: some View {
        let isSoon = CalendarEventRules.isStartingSoon(event, now: now)
        HStack(spacing: LofiMetric.gap) {
            // The user's own calendar color: data, like album artwork, so it is not taken from the theme.
            Capsule()
                .fill(Color(cgColor: event.calendarColor))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(LofiFont.label(12))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                Text(event.isAllDay ? "All day" : event.startDate.formatted(date: .omitted, time: .shortened))
                    .font(LofiFont.counter(10))
                    .foregroundStyle(isSoon ? theme.signal : theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .rowHighlight(isHovering)
        .onHover { isHovering = $0 }
        .opacity(event.endDate < now ? 0.5 : 1)
        .help(tooltip)
        .accessibilityElement(children: .combine)
    }

    private var tooltip: String {
        guard !event.isAllDay, event.startDate < event.endDate else { return event.title }
        return "\(event.title), \((event.startDate..<event.endDate).formatted(date: .omitted, time: .shortened))"
    }
}
