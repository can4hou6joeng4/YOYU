import Foundation

public enum EntryType: String, Codable, Sendable, CaseIterable {
    case expense
    case income
}

public enum EntryCategory {
    public static let expense: [String] = ["餐饮", "饮品", "出行", "购物", "运动", "日用"]
    public static let income: [String] = ["工资", "奖金", "退款"]
}

public enum CoverTheme: String, Codable, Sendable, CaseIterable {
    case mountain
    case headphones
    case racket
    case camera
    case keyboard
    case generic

    public static func infer(from title: String) -> CoverTheme {
        let lower = title.lowercased()
        if lower.contains("球") || lower.contains("网球") || lower.contains("羽毛球") || lower.contains("运动") {
            return .racket
        }
        if lower.contains("雪") || lower.contains("山") || lower.contains("露营") {
            return .mountain
        }
        if lower.contains("耳机") || lower.contains("音箱") || lower.contains("音响") {
            return .headphones
        }
        if lower.contains("相机") || lower.contains("摄影") || lower.contains("镜头") {
            return .camera
        }
        if lower.contains("键盘") || lower.contains("鼠标") || lower.contains("电脑") || lower.contains("显示器") {
            return .keyboard
        }
        return .generic
    }
}

public enum WishStatus: String, Codable, Sendable, Equatable {
    case active
    case ready
    case overdue
}

public enum PlanDeductionMode: String, Codable, Sendable, CaseIterable, Equatable {
    case fixed
    case fullRemaining

    public var title: String {
        switch self {
        case .fixed: "定额留"
        case .fullRemaining: "余全攒"
        }
    }

    public var shortLabel: String {
        switch self {
        case .fixed: "定额"
        case .fullRemaining: "余全攒"
        }
    }
}

public enum BudgetDisplayState: String, Codable, Sendable, Equatable {
    case unconfigured
    case pending
    case available
    case overspent
    case zeroBalance
}

public struct TransactionRecord: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var type: EntryType
    public var category: String
    public var note: String
    public var amountCents: Int
    public var refundedCents: Int
    public var createdAt: Date
    public var affectsToday: Bool

    public var hasTag: Bool {
        !category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var hasCustomNote: Bool {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed != category
    }

    public var displayPrimaryText: String {
        if hasCustomNote {
            return note.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if hasTag {
            return category
        }
        return type == .expense ? "支出" : "收入"
    }

    public var netCents: Int {
        switch type {
        case .expense:
            max(0, amountCents - refundedCents)
        case .income:
            amountCents
        }
    }

    public init(
        id: UUID = UUID(),
        type: EntryType = .expense,
        category: String = "",
        note: String = "",
        amountCents: Int,
        refundedCents: Int = 0,
        createdAt: Date = Date(),
        affectsToday: Bool = true
    ) {
        self.id = id
        self.type = type
        self.category = category
        self.note = note
        self.amountCents = max(0, amountCents)
        self.refundedCents = max(0, refundedCents)
        self.createdAt = createdAt
        self.affectsToday = affectsToday
    }
}

public struct WishPlan: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var title: String
    public var targetCents: Int
    public var savedCents: Int
    public var plannedDays: Int
    public var createdAt: Date
    public var targetDate: Date
    public var dailyReserveCents: Int
    public var plannedDailyCents: Int
    public var deductionMode: PlanDeductionMode
    public var todayDeductedCents: Int
    public var lastDeductedDate: Date?
    public var recalculated: Bool
    public var status: WishStatus
    public var coverTheme: CoverTheme
    public var thumbnailFileName: String?

    public var remainingCents: Int {
        max(0, targetCents - savedCents)
    }

    public var effectiveDailyCents: Int {
        if deductionMode == .fixed, dailyReserveCents > 0 {
            return dailyReserveCents
        }
        return max(1, plannedDailyCents)
    }

    public func estimatedDays(dailyCents: Int? = nil) -> Int {
        guard remainingCents > 0 else { return 0 }
        let pace = max(1, dailyCents ?? effectiveDailyCents)
        return (remainingCents + pace - 1) / pace
    }

    public func estimatedCompletionDate(
        from date: Date,
        dailyCents: Int? = nil,
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> Date {
        let days = estimatedDays(dailyCents: dailyCents)
        return calendar.date(byAddingDays: days, to: date)
    }

    public init(
        id: UUID = UUID(),
        title: String,
        targetCents: Int,
        savedCents: Int = 0,
        plannedDays: Int,
        createdAt: Date = Date(),
        targetDate: Date,
        dailyReserveCents: Int? = nil,
        plannedDailyCents: Int? = nil,
        deductionMode: PlanDeductionMode = .fixed,
        todayDeductedCents: Int = 0,
        lastDeductedDate: Date? = nil,
        recalculated: Bool = false,
        status: WishStatus = .active,
        coverTheme: CoverTheme? = nil,
        thumbnailFileName: String? = nil
    ) {
        self.id = id
        self.title = title
        let safeTarget = max(100, targetCents)
        self.targetCents = safeTarget
        self.savedCents = max(0, min(safeTarget, savedCents))
        let safeDays = max(1, plannedDays)
        self.plannedDays = safeDays
        self.createdAt = createdAt
        self.targetDate = targetDate
        let remaining = max(0, safeTarget - self.savedCents)
        let defaultDaily = max(1, (remaining + safeDays - 1) / safeDays)
        let resolvedPlannedDaily = max(1, plannedDailyCents ?? dailyReserveCents ?? defaultDaily)
        self.plannedDailyCents = resolvedPlannedDaily
        self.deductionMode = deductionMode
        self.dailyReserveCents = dailyReserveCents ?? (deductionMode == .fixed ? min(resolvedPlannedDaily, remaining) : 0)
        self.todayDeductedCents = max(0, todayDeductedCents)
        self.lastDeductedDate = lastDeductedDate
        self.recalculated = recalculated
        self.status = status
        self.coverTheme = coverTheme ?? CoverTheme.infer(from: title)
        self.thumbnailFileName = thumbnailFileName
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, targetCents, savedCents, plannedDays, createdAt, targetDate
        case dailyReserveCents, plannedDailyCents, deductionMode, todayDeductedCents, lastDeductedDate
        case recalculated, status, coverTheme, thumbnailFileName
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.title = try container.decode(String.self, forKey: .title)
        self.targetCents = try container.decode(Int.self, forKey: .targetCents)
        self.savedCents = try container.decode(Int.self, forKey: .savedCents)
        self.plannedDays = try container.decode(Int.self, forKey: .plannedDays)
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.targetDate = try container.decode(Date.self, forKey: .targetDate)
        self.dailyReserveCents = try container.decode(Int.self, forKey: .dailyReserveCents)
        let fallbackDaily = max(1, dailyReserveCents > 0 ? dailyReserveCents : ((max(0, targetCents - savedCents) + max(1, plannedDays) - 1) / max(1, plannedDays)))
        self.plannedDailyCents = max(1, try container.decodeIfPresent(Int.self, forKey: .plannedDailyCents) ?? fallbackDaily)
        self.deductionMode = try container.decodeIfPresent(PlanDeductionMode.self, forKey: .deductionMode) ?? .fixed
        self.todayDeductedCents = max(0, try container.decodeIfPresent(Int.self, forKey: .todayDeductedCents) ?? 0)
        self.lastDeductedDate = try container.decodeIfPresent(Date.self, forKey: .lastDeductedDate)
        self.recalculated = try container.decode(Bool.self, forKey: .recalculated)
        self.status = try container.decode(WishStatus.self, forKey: .status)
        self.coverTheme = try container.decode(CoverTheme.self, forKey: .coverTheme)
        self.thumbnailFileName = try container.decodeIfPresent(String.self, forKey: .thumbnailFileName)
    }
}

/// 纯持有物志（方案 A：录入与流水/余额彻底解耦；方向 3：以购入原价为主、持有天数与折合每日约 ¥X 动态计算）
public struct OwnedItem: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var title: String
    public var priceCents: Int
    public var purchaseDate: Date
    public var coverTheme: CoverTheme
    public var thumbnailFileName: String?

    public init(
        id: UUID = UUID(),
        title: String,
        priceCents: Int,
        purchaseDate: Date,
        coverTheme: CoverTheme? = nil,
        thumbnailFileName: String? = nil
    ) {
        self.id = id
        self.title = title
        self.priceCents = max(0, priceCents)
        self.purchaseDate = purchaseDate
        self.coverTheme = coverTheme ?? CoverTheme.infer(from: title)
        self.thumbnailFileName = thumbnailFileName
    }

    public func holdingDays(on date: Date, calendar: BudgetCalendar = BudgetCalendar()) -> Int {
        max(1, calendar.calendarDays(from: purchaseDate, to: date) + 1)
    }

    public func holdingDurationComponents(
        on date: Date,
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> (years: Int, months: Int, days: Int) {
        let start = calendar.startOfDay(purchaseDate)
        let end = calendar.startOfDay(date)
        guard end >= start else { return (0, 0, 0) }
        let comps = calendar.calendar.dateComponents([.year, .month, .day], from: start, to: end)
        return (max(0, comps.year ?? 0), max(0, comps.month ?? 0), max(0, comps.day ?? 0))
    }

    public func holdingDurationText(
        on date: Date,
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> String {
        let comps = holdingDurationComponents(on: date, calendar: calendar)
        if comps.years >= 1 {
            var result = "\(comps.years)年"
            if comps.months > 0 {
                result += "\(comps.months)个月"
            }
            if comps.days > 0 {
                result += "\(comps.days)天"
            }
            return result
        }
        return "\(holdingDays(on: date, calendar: calendar)) 天"
    }

    public func dailyCostCents(on date: Date, calendar: BudgetCalendar = BudgetCalendar()) -> Int {
        let days = holdingDays(on: date, calendar: calendar)
        return Int((Decimal(priceCents) / Decimal(days)).roundedPlain())
    }
}

public struct BudgetCycleState: Codable, Sendable, Equatable {
    public var cycleID: UUID
    public var cycleName: String
    public var currentBalanceCents: Int
    public var cycleStartDate: Date
    public var paydayDate: Date
    public var paydayAnchorDay: Int
    public var dailyAnchorDate: Date
    public var dailyBudgetAnchorCents: Int
    public var todaySpentCents: Int
    public var todayPlanDeductedCents: Int
    public var updatedAt: Date

    public init(
        cycleID: UUID = UUID(),
        cycleName: String = "12月周期",
        currentBalanceCents: Int,
        cycleStartDate: Date,
        paydayDate: Date,
        paydayAnchorDay: Int,
        dailyAnchorDate: Date,
        dailyBudgetAnchorCents: Int,
        todaySpentCents: Int,
        todayPlanDeductedCents: Int = 0,
        updatedAt: Date
    ) {
        self.cycleID = cycleID
        self.cycleName = cycleName
        self.currentBalanceCents = currentBalanceCents
        self.cycleStartDate = cycleStartDate
        self.paydayDate = paydayDate
        self.paydayAnchorDay = paydayAnchorDay
        self.dailyAnchorDate = dailyAnchorDate
        self.dailyBudgetAnchorCents = dailyBudgetAnchorCents
        self.todaySpentCents = todaySpentCents
        self.todayPlanDeductedCents = max(0, todayPlanDeductedCents)
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case cycleID, cycleName, currentBalanceCents, cycleStartDate, paydayDate
        case paydayAnchorDay, dailyAnchorDate, dailyBudgetAnchorCents
        case todaySpentCents, todayPlanDeductedCents, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.cycleID = try container.decode(UUID.self, forKey: .cycleID)
        self.cycleName = try container.decode(String.self, forKey: .cycleName)
        self.currentBalanceCents = try container.decode(Int.self, forKey: .currentBalanceCents)
        self.cycleStartDate = try container.decode(Date.self, forKey: .cycleStartDate)
        self.paydayDate = try container.decode(Date.self, forKey: .paydayDate)
        self.paydayAnchorDay = try container.decode(Int.self, forKey: .paydayAnchorDay)
        self.dailyAnchorDate = try container.decode(Date.self, forKey: .dailyAnchorDate)
        self.dailyBudgetAnchorCents = try container.decode(Int.self, forKey: .dailyBudgetAnchorCents)
        self.todaySpentCents = try container.decode(Int.self, forKey: .todaySpentCents)
        self.todayPlanDeductedCents = max(0, try container.decodeIfPresent(Int.self, forKey: .todayPlanDeductedCents) ?? 0)
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }
}

public struct YoyuState: Codable, Sendable, Equatable {
    public var isConfigured: Bool
    public var cycle: BudgetCycleState
    public var records: [TransactionRecord]
    public var plans: [WishPlan]
    public var ownedItems: [OwnedItem]
    public var customTags: [String]
    public var incomeCustomTags: [String]
    public var hiddenExpensePresetTags: [String]
    public var hiddenIncomePresetTags: [String]

    public func customTags(for type: EntryType) -> [String] {
        switch type {
        case .expense: customTags
        case .income: incomeCustomTags
        }
    }

    public func hiddenPresetTags(for type: EntryType) -> [String] {
        switch type {
        case .expense: hiddenExpensePresetTags
        case .income: hiddenIncomePresetTags
        }
    }

    public func availableTags(for type: EntryType) -> [String] {
        let presets = type == .expense ? EntryCategory.expense : EntryCategory.income
        let hidden = Set(hiddenPresetTags(for: type))
        var seen = Set<String>()
        var result: [String] = []
        for tag in presets where !hidden.contains(tag) {
            if seen.insert(tag).inserted {
                result.append(tag)
            }
        }
        for tag in customTags(for: type) {
            let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, seen.insert(clean).inserted else { continue }
            result.append(clean)
        }
        return result
    }

    public init(
        isConfigured: Bool = true,
        cycle: BudgetCycleState,
        records: [TransactionRecord],
        plans: [WishPlan],
        ownedItems: [OwnedItem],
        customTags: [String] = [],
        incomeCustomTags: [String] = [],
        hiddenExpensePresetTags: [String] = [],
        hiddenIncomePresetTags: [String] = []
    ) {
        self.isConfigured = isConfigured
        self.cycle = cycle
        self.records = records
        self.plans = plans
        self.ownedItems = ownedItems
        self.customTags = customTags
        self.incomeCustomTags = incomeCustomTags
        self.hiddenExpensePresetTags = hiddenExpensePresetTags
        self.hiddenIncomePresetTags = hiddenIncomePresetTags
    }

    private enum CodingKeys: String, CodingKey {
        case isConfigured, cycle, records, plans, ownedItems, customTags, incomeCustomTags
        case hiddenExpensePresetTags, hiddenIncomePresetTags
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isConfigured = try container.decodeIfPresent(Bool.self, forKey: .isConfigured) ?? true
        self.cycle = try container.decode(BudgetCycleState.self, forKey: .cycle)
        self.records = try container.decode([TransactionRecord].self, forKey: .records)
        self.plans = try container.decode([WishPlan].self, forKey: .plans)
        self.ownedItems = try container.decode([OwnedItem].self, forKey: .ownedItems)
        self.customTags = try container.decodeIfPresent([String].self, forKey: .customTags) ?? []
        self.incomeCustomTags = try container.decodeIfPresent([String].self, forKey: .incomeCustomTags) ?? []
        self.hiddenExpensePresetTags = try container.decodeIfPresent([String].self, forKey: .hiddenExpensePresetTags) ?? []
        self.hiddenIncomePresetTags = try container.decodeIfPresent([String].self, forKey: .hiddenIncomePresetTags) ?? []
    }
}

public struct WidgetRecordSummary: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var title: String
    public var amountCents: Int
    public var isIncome: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        amountCents: Int,
        isIncome: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.amountCents = max(0, amountCents)
        self.isIncome = isIncome
        self.createdAt = createdAt
    }
}

public struct YoyuWidgetPayload: Codable, Sendable, Equatable {
    public var isConfigured: Bool
    public var todayAvailableCents: Int
    public var freeBaselineCents: Int
    public var todaySpentCents: Int
    public var cycleRemainingCents: Int
    public var daysUntilPayday: Int
    public var remainingRatio: Double
    public var displayState: BudgetDisplayState
    public var recentRecords: [WidgetRecordSummary]
    public var updatedAt: Date

    public init(
        isConfigured: Bool = true,
        todayAvailableCents: Int,
        freeBaselineCents: Int = 0,
        todaySpentCents: Int = 0,
        cycleRemainingCents: Int = 0,
        daysUntilPayday: Int,
        remainingRatio: Double,
        displayState: BudgetDisplayState,
        recentRecords: [WidgetRecordSummary] = [],
        updatedAt: Date = Date()
    ) {
        self.isConfigured = isConfigured
        self.todayAvailableCents = todayAvailableCents
        self.freeBaselineCents = max(0, freeBaselineCents)
        self.todaySpentCents = max(0, todaySpentCents)
        self.cycleRemainingCents = cycleRemainingCents
        self.daysUntilPayday = max(1, daysUntilPayday)
        self.remainingRatio = min(1.0, max(0.0, remainingRatio))
        self.displayState = displayState
        self.recentRecords = recentRecords
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case isConfigured, todayAvailableCents, freeBaselineCents, todaySpentCents, cycleRemainingCents, daysUntilPayday, remainingRatio, displayState, recentRecords, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isConfigured = try container.decodeIfPresent(Bool.self, forKey: .isConfigured) ?? true
        self.todayAvailableCents = try container.decode(Int.self, forKey: .todayAvailableCents)
        self.freeBaselineCents = try container.decodeIfPresent(Int.self, forKey: .freeBaselineCents) ?? 0
        self.todaySpentCents = try container.decodeIfPresent(Int.self, forKey: .todaySpentCents) ?? 0
        self.cycleRemainingCents = try container.decodeIfPresent(Int.self, forKey: .cycleRemainingCents) ?? 0
        self.daysUntilPayday = max(1, try container.decode(Int.self, forKey: .daysUntilPayday))
        let ratio = try container.decode(Double.self, forKey: .remainingRatio)
        self.remainingRatio = min(1.0, max(0.0, ratio))
        self.displayState = try container.decode(BudgetDisplayState.self, forKey: .displayState)
        self.recentRecords = try container.decodeIfPresent([WidgetRecordSummary].self, forKey: .recentRecords) ?? []
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    public static let placeholder = YoyuWidgetPayload(
        isConfigured: true,
        todayAvailableCents: 11_750,
        freeBaselineCents: 19_900,
        todaySpentCents: 8_150,
        cycleRemainingCents: 185_000,
        daysUntilPayday: 14,
        remainingRatio: 0.59,
        displayState: .available,
        recentRecords: [
            WidgetRecordSummary(title: "咖啡", amountCents: 2_800),
            WidgetRecordSummary(title: "午餐", amountCents: 3_600),
            WidgetRecordSummary(title: "地铁", amountCents: 600),
        ]
    )
}

/// Queued quick expense recorded directly inside the 4x2 interactive Widget,
/// reconciled atomically into SwiftData the next time the host app launches or resumes.
public struct PendingWidgetEntry: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var amountCents: Int
    public var category: String
    public var note: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        amountCents: Int,
        category: String = "",
        note: String = "桌面小组件",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.amountCents = max(0, amountCents)
        self.category = category
        self.note = note
        self.createdAt = createdAt
    }
}

public struct WidgetQuickEntryState: Codable, Sendable, Equatable {
    public var draftText: String
    public var pendingEntries: [PendingWidgetEntry]
    public var updatedAt: Date

    public init(
        draftText: String = "",
        pendingEntries: [PendingWidgetEntry] = [],
        updatedAt: Date = Date()
    ) {
        self.draftText = draftText
        self.pendingEntries = pendingEntries
        self.updatedAt = updatedAt
    }
}

private extension Decimal {
    func roundedPlain() -> Double {
        var out = Decimal()
        var src = self
        NSDecimalRound(&out, &src, 0, .plain)
        return NSDecimalNumber(decimal: out).doubleValue
    }
}
