import Foundation

#if canImport(ActivityKit)
import ActivityKit

public struct YoyuBudgetActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var todayAvailableCents: Int
        public var todaySpentCents: Int
        public var remainingRatio: Double
        public var isOverspent: Bool
        public var daysUntilPayday: Int
        public var latestRecordTitle: String?
        public var latestRecordAmountCents: Int?
        public var latestRecordIsIncome: Bool

        public init(
            todayAvailableCents: Int,
            todaySpentCents: Int,
            remainingRatio: Double,
            isOverspent: Bool,
            daysUntilPayday: Int,
            latestRecordTitle: String? = nil,
            latestRecordAmountCents: Int? = nil,
            latestRecordIsIncome: Bool = false
        ) {
            self.todayAvailableCents = todayAvailableCents
            self.todaySpentCents = todaySpentCents
            self.remainingRatio = min(1.0, max(0.0, remainingRatio))
            self.isOverspent = isOverspent
            self.daysUntilPayday = max(1, daysUntilPayday)
            self.latestRecordTitle = latestRecordTitle
            self.latestRecordAmountCents = latestRecordAmountCents
            self.latestRecordIsIncome = latestRecordIsIncome
        }

        public static func from(snapshot: YoyuSnapshot) -> ContentState {
            let latest = snapshot.recentRecords.first
            return ContentState(
                todayAvailableCents: snapshot.todayAvailableCents,
                todaySpentCents: snapshot.todaySpentCents,
                remainingRatio: snapshot.todayRemainingRatio,
                isOverspent: snapshot.displayState == .overspent || snapshot.todayAvailableCents < 0,
                daysUntilPayday: snapshot.daysUntilPayday,
                latestRecordTitle: latest?.title,
                latestRecordAmountCents: latest?.amountCents,
                latestRecordIsIncome: latest?.isIncome ?? false
            )
        }

        public static func from(payload: YoyuWidgetPayload) -> ContentState {
            let latest = payload.recentRecords.first
            return ContentState(
                todayAvailableCents: payload.todayAvailableCents,
                todaySpentCents: payload.todaySpentCents,
                remainingRatio: payload.remainingRatio,
                isOverspent: payload.displayState == .overspent || payload.todayAvailableCents < 0,
                daysUntilPayday: payload.daysUntilPayday,
                latestRecordTitle: latest?.title,
                latestRecordAmountCents: latest?.amountCents,
                latestRecordIsIncome: latest?.isIncome ?? false
            )
        }
    }

    public var cycleName: String

    public init(cycleName: String) {
        self.cycleName = cycleName
    }
}
#endif
