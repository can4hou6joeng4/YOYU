import Foundation

public struct BudgetCalendar: Sendable {
    public static let fixedTimeZone: TimeZone = TimeZone(identifier: "Asia/Shanghai")
        ?? TimeZone(secondsFromGMT: 8 * 60 * 60)!

    public var calendar: Calendar

    public init(
        timeZone: TimeZone = BudgetCalendar.fixedTimeZone,
        locale: Locale = Locale(identifier: "zh_CN")
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        calendar.firstWeekday = 2
        self.calendar = calendar
    }

    public func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    public func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
    }

    public func calendarDays(from start: Date, to end: Date) -> Int {
        calendar.dateComponents(
            [.day],
            from: startOfDay(start),
            to: startOfDay(end)
        ).day ?? 0
    }

    public func nextPayday(after date: Date, anchorDay: Int) -> Date {
        let safeAnchor = min(max(anchorDay, 1), 31)
        let monthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: date)
        ) ?? startOfDay(date)

        guard let nextMonth = calendar.date(byAdding: .month, value: 1, to: monthStart),
              let dayRange = calendar.range(of: .day, in: .month, for: nextMonth) else {
            return .distantFuture
        }

        var components = calendar.dateComponents([.year, .month], from: nextMonth)
        components.day = min(safeAnchor, dayRange.count)
        return startOfDay(calendar.date(from: components) ?? nextMonth)
    }

    public func previousPayday(before date: Date, anchorDay: Int) -> Date {
        let safeAnchor = min(max(anchorDay, 1), 31)
        let day = startOfDay(date)
        let monthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: day)
        ) ?? day

        if let currentMonthRange = calendar.range(of: .day, in: .month, for: monthStart) {
            var sameMonthComps = calendar.dateComponents([.year, .month], from: monthStart)
            sameMonthComps.day = min(safeAnchor, currentMonthRange.count)
            if let sameMonthAnchor = calendar.date(from: sameMonthComps) {
                let normalized = startOfDay(sameMonthAnchor)
                if normalized < day {
                    return normalized
                }
            }
        }

        guard let prevMonth = calendar.date(byAdding: .month, value: -1, to: monthStart),
              let prevDayRange = calendar.range(of: .day, in: .month, for: prevMonth) else {
            return .distantPast
        }

        var prevComps = calendar.dateComponents([.year, .month], from: prevMonth)
        prevComps.day = min(safeAnchor, prevDayRange.count)
        return startOfDay(calendar.date(from: prevComps) ?? prevMonth)
    }

    public func anchorDay(for payday: Date) -> Int {
        calendar.component(.day, from: payday)
    }

    public func date(byAddingDays days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: startOfDay(date)) ?? date
    }

    public func shortDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    public func chineseDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: date)
    }
}
