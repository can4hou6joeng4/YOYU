import Foundation

public enum SpendingTrendRange: String, CaseIterable, Sendable, Equatable {
    case sevenDays
    case fourteenDays
    case fullCycle

    public var title: String {
        switch self {
        case .sevenDays: "近 7 天"
        case .fourteenDays: "近 14 天"
        case .fullCycle: "本周期"
        }
    }
}

public struct DailySpendingPoint: Identifiable, Sendable, Equatable {
    public let day: Date
    public let netExpenseCents: Int
    public let expenseRecordCount: Int

    public var id: Date { day }

    public init(day: Date, netExpenseCents: Int, expenseRecordCount: Int) {
        self.day = day
        self.netExpenseCents = max(0, netExpenseCents)
        self.expenseRecordCount = max(0, expenseRecordCount)
    }
}

public struct SpendingTrendCycle: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let startDate: Date
    public let paydayDate: Date
    public let isCurrent: Bool

    public init(
        id: String,
        name: String,
        startDate: Date,
        paydayDate: Date,
        isCurrent: Bool
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.paydayDate = paydayDate
        self.isCurrent = isCurrent
    }
}

public struct DailySpendingSeries: Sendable, Equatable {
    public let range: SpendingTrendRange
    public let points: [DailySpendingPoint]
    public let totalNetExpenseCents: Int
    public let activeDaysCount: Int
    public let maxDayExpenseCents: Int
    public let averagePerElapsedDayCents: Int
    public let cycleElapsedDays: Int
    public let cycleTotalExpenseCents: Int
    public let cycleActiveDaysCount: Int
    public let cycleMaxDayExpenseCents: Int

    public var hasAnyExpense: Bool {
        totalNetExpenseCents > 0
    }

    public init(
        range: SpendingTrendRange,
        points: [DailySpendingPoint],
        totalNetExpenseCents: Int,
        activeDaysCount: Int,
        maxDayExpenseCents: Int,
        averagePerElapsedDayCents: Int,
        cycleElapsedDays: Int,
        cycleTotalExpenseCents: Int,
        cycleActiveDaysCount: Int? = nil,
        cycleMaxDayExpenseCents: Int? = nil
    ) {
        self.range = range
        self.points = points
        self.totalNetExpenseCents = totalNetExpenseCents
        self.activeDaysCount = activeDaysCount
        self.maxDayExpenseCents = maxDayExpenseCents
        self.averagePerElapsedDayCents = averagePerElapsedDayCents
        self.cycleElapsedDays = cycleElapsedDays
        self.cycleTotalExpenseCents = cycleTotalExpenseCents
        self.cycleActiveDaysCount = cycleActiveDaysCount ?? activeDaysCount
        self.cycleMaxDayExpenseCents = cycleMaxDayExpenseCents ?? maxDayExpenseCents
    }
}

/// Pure read-only aggregator for recorded net expenses per natural calendar day (Asia/Shanghai)
/// within the active or historical budget cycle. Refunds reduce the original transaction day via `netCents`.
/// Income, wish savings, manual deductions, and owned-item amortization are excluded.
public enum DailySpendingSeriesBuilder {
    public static func availableCycles(
        records: [TransactionRecord],
        currentCycle: BudgetCycleState,
        calendar: BudgetCalendar = BudgetCalendar(),
        maxHistoryCycles: Int = 60
    ) -> [SpendingTrendCycle] {
        let currentStart = calendar.startOfDay(currentCycle.cycleStartDate)
        let currentPayday = calendar.startOfDay(currentCycle.paydayDate)
        let currentYear = calendar.calendar.component(.year, from: currentPayday)

        var result: [SpendingTrendCycle] = [
            SpendingTrendCycle(
                id: "current",
                name: currentCycle.cycleName,
                startDate: currentStart,
                paydayDate: currentPayday,
                isCurrent: true
            )
        ]

        let earliestExpenseDay = records
            .filter { $0.type == .expense }
            .map { calendar.startOfDay($0.createdAt) }
            .filter { $0 < currentStart }
            .min()

        guard let earliestDay = earliestExpenseDay else {
            return result
        }

        let anchorDay = currentCycle.paydayAnchorDay > 0
            ? currentCycle.paydayAnchorDay
            : calendar.anchorDay(for: currentPayday)

        var cursorPayday = currentStart
        var generated = 0
        while cursorPayday > earliestDay && generated < maxHistoryCycles {
            let prevStart = calendar.previousPayday(before: cursorPayday, anchorDay: anchorDay)
            guard prevStart < cursorPayday else { break }

            let month = calendar.calendar.component(.month, from: cursorPayday)
            let year = calendar.calendar.component(.year, from: cursorPayday)
            let name = year == currentYear ? "\(month)月周期" : "\(year)年\(month)月周期"
            let id = "\(calendar.shortDateString(prevStart))_\(calendar.shortDateString(cursorPayday))"

            result.append(
                SpendingTrendCycle(
                    id: id,
                    name: name,
                    startDate: prevStart,
                    paydayDate: cursorPayday,
                    isCurrent: false
                )
            )
            cursorPayday = prevStart
            generated += 1
        }

        return result
    }

    public static func build(
        records: [TransactionRecord],
        cycle: BudgetCycleState,
        range: SpendingTrendRange,
        now: Date = Date(),
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> DailySpendingSeries {
        let currentWindow = SpendingTrendCycle(
            id: "current",
            name: cycle.cycleName,
            startDate: calendar.startOfDay(cycle.cycleStartDate),
            paydayDate: calendar.startOfDay(cycle.paydayDate),
            isCurrent: true
        )
        return build(
            records: records,
            cycleWindow: currentWindow,
            range: range,
            now: now,
            calendar: calendar
        )
    }

    public static func build(
        records: [TransactionRecord],
        cycleWindow: SpendingTrendCycle,
        range: SpendingTrendRange,
        now: Date = Date(),
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> DailySpendingSeries {
        let today = calendar.startOfDay(now)
        let cycleStart = calendar.startOfDay(cycleWindow.startDate)
        let cycleLastInclusiveDay = calendar.date(byAddingDays: -1, to: calendar.startOfDay(cycleWindow.paydayDate))
        let upperBoundDay = cycleWindow.isCurrent
            ? min(today, max(cycleStart, cycleLastInclusiveDay))
            : max(cycleStart, cycleLastInclusiveDay)

        // Pending current cycle (starts in the future): return an empty 0-spend summary without inventing history.
        if cycleWindow.isCurrent && today < cycleStart {
            return DailySpendingSeries(
                range: range,
                points: [],
                totalNetExpenseCents: 0,
                activeDaysCount: 0,
                maxDayExpenseCents: 0,
                averagePerElapsedDayCents: 0,
                cycleElapsedDays: 0,
                cycleTotalExpenseCents: 0,
                cycleActiveDaysCount: 0,
                cycleMaxDayExpenseCents: 0
            )
        }

        let cycleElapsedDays = max(1, calendar.calendarDays(from: cycleStart, to: upperBoundDay) + 1)

        var buckets: [Date: (cents: Int, count: Int)] = [:]
        var cycleTotal = 0

        for record in records where record.type == .expense {
            let recordDay = calendar.startOfDay(record.createdAt)
            guard recordDay >= cycleStart && recordDay <= upperBoundDay else { continue }
            let net = record.netCents
            cycleTotal += net
            let existing = buckets[recordDay] ?? (0, 0)
            buckets[recordDay] = (existing.cents + net, existing.count + (net > 0 ? 1 : 0))
        }

        let cycleActiveDays = buckets.values.filter { $0.cents > 0 }.count
        let cycleMaxDay = buckets.values.map(\.cents).max() ?? 0

        let desiredSpan: Int
        switch range {
        case .sevenDays:
            desiredSpan = 7
        case .fourteenDays:
            desiredSpan = 14
        case .fullCycle:
            desiredSpan = cycleElapsedDays
        }

        let actualSpan = max(1, min(desiredSpan, cycleElapsedDays))
        let windowStart = calendar.date(byAddingDays: -(actualSpan - 1), to: upperBoundDay)

        var points: [DailySpendingPoint] = []
        points.reserveCapacity(actualSpan)
        for offset in 0..<actualSpan {
            let day = calendar.date(byAddingDays: offset, to: windowStart)
            let bucket = buckets[day] ?? (0, 0)
            points.append(
                DailySpendingPoint(
                    day: day,
                    netExpenseCents: bucket.cents,
                    expenseRecordCount: bucket.count
                )
            )
        }

        let windowTotal = points.reduce(0) { $0 + $1.netExpenseCents }
        let activeDays = points.filter { $0.netExpenseCents > 0 }.count
        let maxDay = points.map(\.netExpenseCents).max() ?? 0
        let avgPerElapsedDay = cycleTotal / cycleElapsedDays

        return DailySpendingSeries(
            range: range,
            points: points,
            totalNetExpenseCents: windowTotal,
            activeDaysCount: activeDays,
            maxDayExpenseCents: maxDay,
            averagePerElapsedDayCents: avgPerElapsedDay,
            cycleElapsedDays: cycleElapsedDays,
            cycleTotalExpenseCents: cycleTotal,
            cycleActiveDaysCount: cycleActiveDays,
            cycleMaxDayExpenseCents: cycleMaxDay
        )
    }
}
