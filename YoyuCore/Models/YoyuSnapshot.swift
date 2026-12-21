import Foundation

public struct YoyuSnapshot: Sendable, Equatable {
    public var isConfigured: Bool
    public var cycleID: UUID
    public var cycleName: String
    public var daysUntilPayday: Int
    public var daysUntilStart: Int
    public var dailyBudgetCents: Int
    public var dailyWishReserveCents: Int
    public var todaySpentCents: Int
    public var todayPlanDeductedCents: Int
    public var todayAvailableCents: Int
    public var todayRemainingRatio: Double
    public var currentBalanceCents: Int
    public var displayState: BudgetDisplayState
    public var paydayDate: Date
    public var cycleStartDate: Date
    public var overduePlanCount: Int
    public var recentRecords: [WidgetRecordSummary]
    public var updatedAt: Date

    public init(
        isConfigured: Bool = true,
        cycleID: UUID = UUID(),
        cycleName: String = "12月周期",
        daysUntilPayday: Int,
        daysUntilStart: Int = 0,
        dailyBudgetCents: Int,
        dailyWishReserveCents: Int = 0,
        todaySpentCents: Int,
        todayPlanDeductedCents: Int = 0,
        todayAvailableCents: Int,
        todayRemainingRatio: Double,
        currentBalanceCents: Int,
        displayState: BudgetDisplayState,
        paydayDate: Date,
        cycleStartDate: Date,
        overduePlanCount: Int = 0,
        recentRecords: [WidgetRecordSummary] = [],
        updatedAt: Date
    ) {
        self.isConfigured = isConfigured
        self.cycleID = cycleID
        self.cycleName = cycleName
        self.daysUntilPayday = max(1, daysUntilPayday)
        self.daysUntilStart = max(0, daysUntilStart)
        self.dailyBudgetCents = dailyBudgetCents
        self.dailyWishReserveCents = dailyWishReserveCents
        self.todaySpentCents = todaySpentCents
        self.todayPlanDeductedCents = max(0, todayPlanDeductedCents)
        self.todayAvailableCents = todayAvailableCents
        self.todayRemainingRatio = min(1.0, max(0.0, todayRemainingRatio))
        self.currentBalanceCents = currentBalanceCents
        self.displayState = displayState
        self.paydayDate = paydayDate
        self.cycleStartDate = cycleStartDate
        self.overduePlanCount = overduePlanCount
        self.recentRecords = recentRecords
        self.updatedAt = updatedAt
    }

    public var widgetPayload: YoyuWidgetPayload {
        YoyuWidgetPayload(
            isConfigured: isConfigured,
            todayAvailableCents: todayAvailableCents,
            freeBaselineCents: max(0, dailyBudgetCents - dailyWishReserveCents),
            todaySpentCents: todaySpentCents,
            cycleRemainingCents: currentBalanceCents,
            daysUntilPayday: daysUntilPayday,
            remainingRatio: todayRemainingRatio,
            displayState: displayState,
            recentRecords: recentRecords,
            updatedAt: updatedAt
        )
    }
}

public struct YoyuResolution: Sendable, Equatable {
    public var state: YoyuState
    public var snapshot: YoyuSnapshot

    public init(state: YoyuState, snapshot: YoyuSnapshot) {
        self.state = state
        self.snapshot = snapshot
    }
}
