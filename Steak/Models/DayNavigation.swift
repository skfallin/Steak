import Foundation

enum DayNavigation {
    /// From the start of `day` to the start of the next day (DST-safe, unlike adding 86 400 s).
    static func range(of day: Date, calendar: Calendar = .current) -> Range<Date> {
        let start = calendar.startOfDay(for: day)
        return start..<(calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400))
    }

    /// The days of the entries, as starts of day in the current time zone, like `range(of:)` reads them.
    static func loggedDays(_ days: [Date], calendar: Calendar = .current) -> Set<Date> {
        Set(days.map(calendar.startOfDay))
    }

    /// "Oggi, 13 dicembre" · "Ieri" · "Sabato 12 dicembre" (year appended when it differs from `now`'s).
    static func subtitle(for day: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        func style() -> Date.FormatStyle {
            Date.FormatStyle(locale: Locale(identifier: "it_IT"), calendar: calendar, timeZone: calendar.timeZone)
        }
        if calendar.isDate(day, inSameDayAs: now) {
            return "Oggi, " + day.formatted(style().day().month(.wide))
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(day, inSameDayAs: yesterday) {
            return "Ieri"
        }
        let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: now)
        let text = sameYear
            ? day.formatted(style().weekday(.wide).day().month(.wide))
            : day.formatted(style().weekday(.wide).day().month(.wide).year())
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Keeps following "today" across midnight, but never moves a day the user navigated to on purpose.
    static func dayAfterBecomingActive(selected: Date, lastActive: Date, now: Date = .now, calendar: Calendar = .current) -> Date {
        calendar.isDate(selected, inSameDayAs: lastActive) ? calendar.startOfDay(for: now) : selected
    }
}
