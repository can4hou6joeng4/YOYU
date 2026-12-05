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

public struct DailySpendingSeries: Sendable, Equatable {
    public let range: SpendingTrendRange
    public let points: [DailySpendingPoint]
    public let totalNetExpenseCents: Int
    public let activeDaysCount: Int
    public let maxDayExpenseCents: Int
    public let averagePerElapsedDayCents: Int
    public let cycleElapsedDays: Int
    public let cycleTotalExpenseCents: Int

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
        cycleTotalExpenseCents: Int
    ) {
        self.range = range
        self.points = points
        self.totalNetExpenseCents = totalNetExpenseCents
        self.activeDaysCount = activeDaysCount
        self.maxDayExpenseCents = maxDayExpenseCents
        self.averagePerElapsedDayCents = averagePerElapsedDayCents
        self.cycleElapsedDays = cycleElapsedDays
        self.cycleTotalExpenseCents = cycleTotalExpenseCents
    }
}

/// Pure read-only aggregator for recorded net expenses per natural calendar day (Asia/Shanghai)
/// within the active budget cycle. Refunds reduce the original transaction day via `netCents`.
/// Income, wish savings, manual deductions, and owned-item amortization are excluded.
public enum DailySpendingSeriesBuilder {
    public static func build(
        records: [TransactionRecord],
        cycle: BudgetCycleState,
        range: SpendingTrendRange,
        now: Date = Date(),
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> DailySpendingSeries {
        let today = calendar.startOfDay(now)
        let cycleStart = calendar.startOfDay(cycle.cycleStartDate)
        let cycleLastInclusiveDay = calendar.date(byAddingDays: -1, to: calendar.startOfDay(cycle.paydayDate))
        let upperBoundDay = min(today, max(cycleStart, cycleLastInclusiveDay))

        // Pending cycle (starts in the future): return an empty 0-spend summary without inventing history.
        if today < cycleStart {
            return DailySpendingSeries(
                range: range,
                points: [],
                totalNetExpenseCents: 0,
                activeDaysCount: 0,
                maxDayExpenseCents: 0,
                averagePerElapsedDayCents: 0,
                cycleElapsedDays: 0,
                cycleTotalExpenseCents: 0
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
            cycleTotalExpenseCents: cycleTotal
        )
    }
}
