import Foundation

public struct BudgetResolver: Sendable {
    public let calendar: BudgetCalendar

    public init(calendar: BudgetCalendar = BudgetCalendar()) {
        self.calendar = calendar
    }

    public static func computeDailyAnchorCents(
        balanceCents: Int,
        today: Date,
        payday: Date,
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> Int {
        let days = max(1, calendar.calendarDays(from: today, to: payday))
        let safeBalance = max(0, balanceCents)
        let perDay = Decimal(safeBalance) / Decimal(days)
        var rounded = Decimal()
        var raw = perDay
        NSDecimalRound(&rounded, &raw, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    public static func remainingDays(
        for plan: WishPlan,
        on date: Date,
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> Int {
        let startDay = calendar.startOfDay(date)
        let targetDay = calendar.startOfDay(plan.targetDate)
        return max(0, calendar.calendarDays(from: startDay, to: targetDay))
    }

    public func resolve(_ state: YoyuState, now: Date = Date()) -> YoyuResolution {
        var next = state
        let today = calendar.startOfDay(now)

        if !next.isConfigured {
            let snapshot = YoyuSnapshot(
                isConfigured: false,
                cycleID: next.cycle.cycleID,
                cycleName: next.cycle.cycleName,
                daysUntilPayday: 1,
                daysUntilStart: 0,
                dailyBudgetCents: 0,
                dailyWishReserveCents: 0,
                todaySpentCents: 0,
                todayAvailableCents: 0,
                todayRemainingRatio: 0,
                currentBalanceCents: 0,
                displayState: .unconfigured,
                paydayDate: next.cycle.paydayDate,
                cycleStartDate: next.cycle.cycleStartDate,
                overduePlanCount: 0,
                updatedAt: next.cycle.updatedAt
            )
            return YoyuResolution(state: next, snapshot: snapshot)
        }

        let startDay = calendar.startOfDay(next.cycle.cycleStartDate)
        let paydayDay = calendar.startOfDay(next.cycle.paydayDate)
        if startDay > today {
            let daysUntilStart = max(1, calendar.calendarDays(from: today, to: startDay))
            let cycleDays = max(1, calendar.calendarDays(from: startDay, to: paydayDay))
            let projectedDaily = Self.computeDailyAnchorCents(
                balanceCents: next.cycle.currentBalanceCents,
                today: startDay,
                payday: paydayDay,
                calendar: calendar
            )
            let snapshot = YoyuSnapshot(
                isConfigured: true,
                cycleID: next.cycle.cycleID,
                cycleName: next.cycle.cycleName,
                daysUntilPayday: cycleDays,
                daysUntilStart: daysUntilStart,
                dailyBudgetCents: projectedDaily,
                dailyWishReserveCents: 0,
                todaySpentCents: 0,
                todayAvailableCents: projectedDaily,
                todayRemainingRatio: 1.0,
                currentBalanceCents: next.cycle.currentBalanceCents,
                displayState: .pending,
                paydayDate: next.cycle.paydayDate,
                cycleStartDate: next.cycle.cycleStartDate,
                overduePlanCount: 0,
                updatedAt: next.cycle.updatedAt
            )
            return YoyuResolution(state: next, snapshot: snapshot)
        }

        var cursorDay = calendar.startOfDay(next.cycle.dailyAnchorDate)
        if cursorDay < startDay {
            cursorDay = startDay
        }
        var isFirstElapsedDay = true

        var guardSteps = 0
        while cursorDay < today && guardSteps < 3650 {
            guardSteps += 1
            let spentAndManualOnDay = isFirstElapsedDay
                ? (next.cycle.todaySpentCents + next.cycle.todayPlanDeductedCents)
                : 0
            let dayAllowance = max(0, next.cycle.dailyBudgetAnchorCents - spentAndManualOnDay)
            settleActivePlans(&next, on: cursorDay, availableAllowanceCents: dayAllowance)

            cursorDay = calendar.date(byAddingDays: 1, to: cursorDay)
            isFirstElapsedDay = false
            next.cycle.todaySpentCents = 0
            next.cycle.todayPlanDeductedCents = 0
            next.cycle.dailyAnchorDate = cursorDay

            rolloverPaydayIfNeeded(&next, at: cursorDay, now: now)
            refreshPlanStatusesAndReserves(&next, on: cursorDay)

            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: next.cycle.currentBalanceCents,
                today: cursorDay,
                payday: next.cycle.paydayDate,
                calendar: calendar
            )
            next.cycle.updatedAt = now
        }

        rolloverPaydayIfNeeded(&next, at: today, now: now)
        refreshPlanStatusesAndReserves(&next, on: today)

        let daysUntilPayday = max(1, calendar.calendarDays(from: today, to: next.cycle.paydayDate))
        let dailyBudget = next.cycle.dailyBudgetAnchorCents
        let dailyWishReserve = next.plans
            .filter { $0.status == .active && $0.deductionMode == .fixed }
            .reduce(0) { $0 + $1.dailyReserveCents }

        let freeBaseline = max(0, dailyBudget - dailyWishReserve)
        let todayAvailable = dailyBudget - dailyWishReserve - next.cycle.todaySpentCents - next.cycle.todayPlanDeductedCents
        let remainingRatio: Double
        if freeBaseline > 0 {
            remainingRatio = min(1.0, max(0.0, Double(todayAvailable) / Double(freeBaseline)))
        } else {
            remainingRatio = 0
        }

        let displayState: BudgetDisplayState
        if next.cycle.currentBalanceCents <= 0 {
            displayState = .zeroBalance
        } else if todayAvailable < 0 {
            displayState = .overspent
        } else {
            displayState = .available
        }

        let overdueCount = next.plans.filter { $0.status == .overdue }.count
        let recentSummaries = next.records
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(4)
            .map { rec in
                WidgetRecordSummary(
                    id: rec.id,
                    title: rec.displayPrimaryText,
                    amountCents: rec.netCents,
                    isIncome: rec.type == .income,
                    createdAt: rec.createdAt
                )
            }

        let snapshot = YoyuSnapshot(
            isConfigured: true,
            cycleID: next.cycle.cycleID,
            cycleName: next.cycle.cycleName,
            daysUntilPayday: daysUntilPayday,
            daysUntilStart: 0,
            dailyBudgetCents: dailyBudget,
            dailyWishReserveCents: dailyWishReserve,
            todaySpentCents: next.cycle.todaySpentCents,
            todayPlanDeductedCents: next.cycle.todayPlanDeductedCents,
            todayAvailableCents: todayAvailable,
            todayRemainingRatio: remainingRatio,
            currentBalanceCents: next.cycle.currentBalanceCents,
            displayState: displayState,
            paydayDate: next.cycle.paydayDate,
            cycleStartDate: next.cycle.cycleStartDate,
            overduePlanCount: overdueCount,
            recentRecords: recentSummaries,
            updatedAt: next.cycle.updatedAt
        )

        return YoyuResolution(state: next, snapshot: snapshot)
    }

    private func todayStartingBalanceCents(for cycle: BudgetCycleState) -> Int {
        cycle.currentBalanceCents + cycle.todaySpentCents + cycle.todayPlanDeductedCents
    }

    private func settleActivePlans(
        _ next: inout YoyuState,
        on day: Date,
        availableAllowanceCents: Int
    ) {
        let fixedDemands: [(index: Int, req: Int)] = next.plans.indices.compactMap { idx in
            let plan = next.plans[idx]
            guard plan.status == .active,
                  plan.deductionMode == .fixed,
                  plan.remainingCents > 0,
                  plan.dailyReserveCents > 0 else { return nil }
            return (idx, min(plan.dailyReserveCents, plan.remainingCents))
        }
        let fixedPool = min(next.cycle.currentBalanceCents, availableAllowanceCents)
        let fixedAllocated = distributePool(fixedPool, across: fixedDemands, in: &next)

        let remainingAllowance = max(0, min(next.cycle.currentBalanceCents, availableAllowanceCents - fixedAllocated))
        guard remainingAllowance > 0 else { return }

        let fullDemands: [(index: Int, req: Int)] = next.plans.indices.compactMap { idx in
            let plan = next.plans[idx]
            guard plan.status == .active,
                  plan.deductionMode == .fullRemaining,
                  plan.remainingCents > 0 else { return nil }
            return (idx, plan.remainingCents)
        }
        _ = distributePool(remainingAllowance, across: fullDemands, in: &next)
    }

    private func distributePool(
        _ maxPool: Int,
        across demands: [(index: Int, req: Int)],
        in next: inout YoyuState
    ) -> Int {
        guard !demands.isEmpty, maxPool > 0 else { return 0 }
        let totalNeeded = demands.reduce(0) { $0 + $1.req }
        let pool = min(next.cycle.currentBalanceCents, maxPool, totalNeeded)
        guard pool > 0, totalNeeded > 0 else { return 0 }

        var allocations = Array(repeating: 0, count: demands.count)
        var allocated = 0
        for (i, item) in demands.enumerated() {
            let cap = min(item.req, next.plans[item.index].remainingCents)
            let share = min(cap, Int((Int64(item.req) * Int64(pool)) / Int64(totalNeeded)))
            allocations[i] = share
            allocated += share
        }

        var leftover = pool - allocated
        if leftover > 0 {
            for (i, item) in demands.enumerated() where leftover > 0 {
                let cap = min(item.req, next.plans[item.index].remainingCents)
                let room = cap - allocations[i]
                if room > 0 {
                    let add = min(room, leftover)
                    allocations[i] += add
                    allocated += add
                    leftover -= add
                }
            }
        }

        guard allocated > 0 else { return 0 }
        for (i, item) in demands.enumerated() where allocations[i] > 0 {
            next.plans[item.index].savedCents += allocations[i]
        }
        next.cycle.currentBalanceCents = max(0, next.cycle.currentBalanceCents - allocated)
        return allocated
    }

    private func refreshPlanStatusesAndReserves(_ next: inout YoyuState, on day: Date) {
        for idx in next.plans.indices {
            if let last = next.plans[idx].lastDeductedDate, !calendar.isSameDay(last, day) {
                next.plans[idx].todayDeductedCents = 0
            }
            guard next.plans[idx].status == .active else { continue }
            if next.plans[idx].savedCents >= next.plans[idx].targetCents {
                next.plans[idx].status = .ready
                next.plans[idx].dailyReserveCents = 0
                continue
            }
            let remDays = Self.remainingDays(for: next.plans[idx], on: day, calendar: calendar)
            if next.plans[idx].deductionMode == .fullRemaining {
                next.plans[idx].dailyReserveCents = 0
                let estDays = max(1, next.plans[idx].estimatedDays())
                next.plans[idx].plannedDays = estDays
                next.plans[idx].targetDate = calendar.date(byAddingDays: estDays, to: day)
            } else if remDays <= 0 {
                next.plans[idx].status = .overdue
                next.plans[idx].dailyReserveCents = 0
            } else {
                let neededDaily = (next.plans[idx].remainingCents + remDays - 1) / remDays
                let newDaily = min(
                    next.plans[idx].remainingCents,
                    max(next.plans[idx].plannedDailyCents, neededDaily)
                )
                if newDaily != next.plans[idx].dailyReserveCents {
                    next.plans[idx].recalculated = true
                }
                next.plans[idx].dailyReserveCents = newDaily
            }
        }
    }

    private func rolloverPaydayIfNeeded(_ next: inout YoyuState, at day: Date, now: Date) {
        while calendar.startOfDay(next.cycle.paydayDate) <= day {
            let oldPayday = calendar.startOfDay(next.cycle.paydayDate)
            let newPayday = calendar.nextPayday(after: oldPayday, anchorDay: next.cycle.paydayAnchorDay)
            let paydayMonth = calendar.calendar.component(.month, from: newPayday)
            next.cycle.cycleID = UUID()
            next.cycle.cycleName = "\(paydayMonth)月周期"
            next.cycle.cycleStartDate = oldPayday
            next.cycle.paydayDate = newPayday
            next.cycle.todaySpentCents = 0
            next.cycle.todayPlanDeductedCents = 0
            next.cycle.dailyAnchorDate = day
            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: next.cycle.currentBalanceCents,
                today: day,
                payday: newPayday,
                calendar: calendar
            )
            next.cycle.updatedAt = now
        }
    }

    // MARK: - Transactions

    private func registerCustomTagIfNeeded(_ tag: String, for type: EntryType, in next: inout YoyuState) {
        let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        switch type {
        case .expense:
            if EntryCategory.expense.contains(clean) {
                next.hiddenExpensePresetTags.removeAll { $0 == clean }
            } else if !next.customTags.contains(clean) {
                next.customTags.append(clean)
            }
        case .income:
            if EntryCategory.income.contains(clean) {
                next.hiddenIncomePresetTags.removeAll { $0 == clean }
            } else if !next.incomeCustomTags.contains(clean) {
                next.incomeCustomTags.append(clean)
            }
        }
    }

    public func deleteCustomTag(
        _ state: YoyuState,
        tag: String,
        type: EntryType,
        now: Date = Date()
    ) -> YoyuResolution {
        let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return resolve(state, now: now) }
        var next = resolve(state, now: now).state
        switch type {
        case .expense:
            next.customTags.removeAll { $0 == clean }
            if EntryCategory.expense.contains(clean), !next.hiddenExpensePresetTags.contains(clean) {
                next.hiddenExpensePresetTags.append(clean)
            }
        case .income:
            next.incomeCustomTags.removeAll { $0 == clean }
            if EntryCategory.income.contains(clean), !next.hiddenIncomePresetTags.contains(clean) {
                next.hiddenIncomePresetTags.append(clean)
            }
        }
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func addRecord(
        _ state: YoyuState,
        id: UUID = UUID(),
        type: EntryType,
        category: String = "",
        note: String = "",
        amountCents: Int,
        affectsToday: Bool = true,
        now: Date = Date()
    ) -> YoyuResolution {
        guard amountCents > 0 else { return resolve(state, now: now) }
        var next = resolve(state, now: now).state
        let cleanCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        registerCustomTagIfNeeded(cleanCategory, for: type, in: &next)

        let rec = TransactionRecord(
            id: id,
            type: type,
            category: cleanCategory,
            note: trimmedNote,
            amountCents: amountCents,
            createdAt: now,
            affectsToday: type == .expense ? affectsToday : true
        )
        next.records.insert(rec, at: 0)

        if type == .expense {
            next.cycle.currentBalanceCents = max(0, next.cycle.currentBalanceCents - amountCents)
            if affectsToday {
                next.cycle.todaySpentCents += amountCents
            } else {
                next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                    balanceCents: todayStartingBalanceCents(for: next.cycle),
                    today: now,
                    payday: next.cycle.paydayDate,
                    calendar: calendar
                )
            }
        } else {
            next.cycle.currentBalanceCents += amountCents
            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: todayStartingBalanceCents(for: next.cycle),
                today: now,
                payday: next.cycle.paydayDate,
                calendar: calendar
            )
        }
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func updateRecordTag(
        _ state: YoyuState,
        recordId: UUID,
        category: String,
        note: String? = nil,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        guard let idx = next.records.firstIndex(where: { $0.id == recordId }) else {
            return resolve(next, now: now)
        }
        let cleanTag = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let oldCategory = next.records[idx].category.trimmingCharacters(in: .whitespacesAndNewlines)
        let oldNote = next.records[idx].note.trimmingCharacters(in: .whitespacesAndNewlines)
        next.records[idx].category = cleanTag
        if let note {
            next.records[idx].note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        } else if !cleanTag.isEmpty && cleanTag != oldCategory && oldNote == oldCategory {
            next.records[idx].note = ""
        }
        registerCustomTagIfNeeded(cleanTag, for: next.records[idx].type, in: &next)
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    /// Replays widget-queued quick entries chronologically without duplicating IDs already saved.
    public func reconcileWidgetEntries(
        _ state: YoyuState,
        pendingEntries: [PendingWidgetEntry],
        now: Date = Date()
    ) -> (resolution: YoyuResolution, importedIDs: [UUID]) {
        guard state.isConfigured else {
            return (resolve(state, now: now), [])
        }
        let existingIDs = Set(state.records.map(\.id))
        let unimported = pendingEntries
            .filter { $0.amountCents > 0 && !existingIDs.contains($0.id) }
            .sorted { $0.createdAt < $1.createdAt }

        guard !unimported.isEmpty else {
            return (resolve(state, now: now), [])
        }

        var working = state
        var imported: [UUID] = []
        for entry in unimported {
            let entryDay = calendar.startOfDay(entry.createdAt)
            let startDay = calendar.startOfDay(working.cycle.cycleStartDate)
            if entryDay < startDay {
                imported.append(entry.id)
                continue
            }
            working = addRecord(
                working,
                id: entry.id,
                type: .expense,
                category: entry.category,
                note: entry.note,
                amountCents: entry.amountCents,
                affectsToday: true,
                now: entry.createdAt
            ).state
            imported.append(entry.id)
        }
        return (resolve(working, now: now), imported)
    }

    public func refundRecord(
        _ state: YoyuState,
        recordId: UUID,
        refundCents: Int,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        guard let idx = next.records.firstIndex(where: { $0.id == recordId }),
              next.records[idx].type == .expense else {
            return resolve(next, now: now)
        }

        let capped = min(next.records[idx].netCents, max(0, refundCents))
        guard capped > 0 else { return resolve(next, now: now) }

        next.records[idx].refundedCents += capped
        next.cycle.currentBalanceCents += capped

        if calendar.isSameDay(next.records[idx].createdAt, now) && next.records[idx].affectsToday {
            next.cycle.todaySpentCents = max(0, next.cycle.todaySpentCents - capped)
        } else {
            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: todayStartingBalanceCents(for: next.cycle),
                today: now,
                payday: next.cycle.paydayDate,
                calendar: calendar
            )
        }
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func deleteRecord(
        _ state: YoyuState,
        recordId: UUID,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        guard let idx = next.records.firstIndex(where: { $0.id == recordId }) else {
            return resolve(next, now: now)
        }
        let rec = next.records.remove(at: idx)
        let net = rec.netCents

        if rec.type == .expense {
            next.cycle.currentBalanceCents += net
            if calendar.isSameDay(rec.createdAt, now) && rec.affectsToday {
                next.cycle.todaySpentCents = max(0, next.cycle.todaySpentCents - net)
            } else {
                next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                    balanceCents: todayStartingBalanceCents(for: next.cycle),
                    today: now,
                    payday: next.cycle.paydayDate,
                    calendar: calendar
                )
            }
        } else {
            next.cycle.currentBalanceCents = max(0, next.cycle.currentBalanceCents - net)
            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: todayStartingBalanceCents(for: next.cycle),
                today: now,
                payday: next.cycle.paydayDate,
                calendar: calendar
            )
        }
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    // MARK: - 6-Step Wish Plans

    public func createPlan(
        _ state: YoyuState,
        id: UUID = UUID(),
        title: String,
        targetCents: Int,
        plannedDays: Int = 14,
        plannedDailyCents: Int? = nil,
        deductionMode: PlanDeductionMode = .fixed,
        coverTheme: CoverTheme? = nil,
        thumbnailFileName: String? = nil,
        now: Date = Date()
    ) -> YoyuResolution {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, targetCents > 0 else { return resolve(state, now: now) }

        var next = resolve(state, now: now).state
        let today = calendar.startOfDay(now)
        let resolvedDaily: Int
        let days: Int
        if let explicitDaily = plannedDailyCents, explicitDaily > 0 {
            resolvedDaily = min(targetCents, explicitDaily)
            days = max(1, (targetCents + resolvedDaily - 1) / resolvedDaily)
        } else {
            days = max(1, plannedDays)
            resolvedDaily = max(1, (targetCents + days - 1) / days)
        }
        let targetDate = calendar.date(byAddingDays: days, to: today)

        let plan = WishPlan(
            id: id,
            title: trimmed,
            targetCents: targetCents,
            savedCents: 0,
            plannedDays: days,
            createdAt: today,
            targetDate: targetDate,
            dailyReserveCents: deductionMode == .fixed ? min(resolvedDaily, targetCents) : 0,
            plannedDailyCents: resolvedDaily,
            deductionMode: deductionMode,
            coverTheme: coverTheme ?? CoverTheme.infer(from: trimmed),
            thumbnailFileName: thumbnailFileName
        )
        next.plans.insert(plan, at: 0)
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func updatePlan(
        _ state: YoyuState,
        planId: UUID,
        title: String,
        targetCents: Int,
        plannedDailyCents: Int,
        deductionMode: PlanDeductionMode,
        coverTheme: CoverTheme? = nil,
        thumbnailFileName: String? = nil,
        now: Date = Date()
    ) -> YoyuResolution {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, targetCents > 0, plannedDailyCents > 0 else {
            return resolve(state, now: now)
        }
        var next = resolve(state, now: now).state
        guard let idx = next.plans.firstIndex(where: { $0.id == planId }) else {
            return resolve(next, now: now)
        }

        let today = calendar.startOfDay(now)
        let safeTarget = max(100, targetCents)
        let safeDaily = min(safeTarget, max(1, plannedDailyCents))
        let oldSaved = next.plans[idx].savedCents
        let excessCents = max(0, oldSaved - safeTarget)

        next.plans[idx].title = trimmed
        next.plans[idx].targetCents = safeTarget
        next.plans[idx].savedCents = min(safeTarget, oldSaved)
        next.plans[idx].plannedDailyCents = safeDaily
        next.plans[idx].deductionMode = deductionMode
        next.plans[idx].coverTheme = coverTheme ?? CoverTheme.infer(from: trimmed)
        next.plans[idx].thumbnailFileName = thumbnailFileName

        if excessCents > 0 {
            if let last = next.plans[idx].lastDeductedDate, calendar.isSameDay(last, now) {
                let refundToday = min(excessCents, next.plans[idx].todayDeductedCents, next.cycle.todayPlanDeductedCents)
                next.plans[idx].todayDeductedCents = max(0, next.plans[idx].todayDeductedCents - refundToday)
                next.cycle.todayPlanDeductedCents = max(0, next.cycle.todayPlanDeductedCents - refundToday)
            }
            next.cycle.currentBalanceCents += excessCents
            next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
                balanceCents: todayStartingBalanceCents(for: next.cycle),
                today: today,
                payday: next.cycle.paydayDate,
                calendar: calendar
            )
        }

        let remaining = next.plans[idx].remainingCents
        if remaining <= 0 {
            next.plans[idx].status = .ready
            next.plans[idx].dailyReserveCents = 0
            next.plans[idx].plannedDays = 1
            next.plans[idx].targetDate = today
        } else {
            let days = max(1, (remaining + safeDaily - 1) / safeDaily)
            next.plans[idx].status = .active
            next.plans[idx].plannedDays = days
            next.plans[idx].targetDate = calendar.date(byAddingDays: days, to: today)
            next.plans[idx].dailyReserveCents = deductionMode == .fixed ? min(safeDaily, remaining) : 0
        }
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func deductFromTodayAvailable(
        _ state: YoyuState,
        planId: UUID,
        mode: PlanDeductionMode,
        fixedAmountCents: Int? = nil,
        now: Date = Date()
    ) -> (resolution: YoyuResolution, deductedCents: Int) {
        let resolved = resolve(state, now: now)
        var next = resolved.state
        guard let idx = next.plans.firstIndex(where: { $0.id == planId }) else {
            return (resolved, 0)
        }

        let availableToday = max(0, resolved.snapshot.todayAvailableCents)
        let maxPool = min(availableToday, next.cycle.currentBalanceCents, next.plans[idx].remainingCents)
        let deduct: Int
        switch mode {
        case .fullRemaining:
            deduct = maxPool
        case .fixed:
            let desired = max(0, fixedAmountCents ?? next.plans[idx].plannedDailyCents)
            deduct = min(desired, maxPool)
        }

        guard deduct > 0 else {
            return (resolved, 0)
        }

        let today = calendar.startOfDay(now)
        next.plans[idx].savedCents += deduct
        if let last = next.plans[idx].lastDeductedDate, calendar.isSameDay(last, today) {
            next.plans[idx].todayDeductedCents += deduct
        } else {
            next.plans[idx].todayDeductedCents = deduct
        }
        next.plans[idx].lastDeductedDate = today
        if next.plans[idx].savedCents >= next.plans[idx].targetCents {
            next.plans[idx].status = .ready
            next.plans[idx].dailyReserveCents = 0
        } else if next.plans[idx].deductionMode == .fixed {
            next.plans[idx].dailyReserveCents = min(next.plans[idx].dailyReserveCents, next.plans[idx].remainingCents)
        }

        next.cycle.currentBalanceCents = max(0, next.cycle.currentBalanceCents - deduct)
        next.cycle.todayPlanDeductedCents += deduct
        next.cycle.updatedAt = now
        return (resolve(next, now: now), deduct)
    }

    public func attachPlanThumbnail(
        _ state: YoyuState,
        planId: UUID,
        thumbnailFileName: String,
        now: Date = Date()
    ) -> YoyuResolution? {
        guard !thumbnailFileName.isEmpty,
              var next = Optional(state),
              let idx = next.plans.firstIndex(where: { $0.id == planId }),
              next.plans[idx].thumbnailFileName == nil else {
            return nil
        }
        next.plans[idx].thumbnailFileName = thumbnailFileName
        return resolve(next, now: now)
    }

    public func postponePlan(
        _ state: YoyuState,
        planId: UUID,
        additionalDays: Int,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        guard let idx = next.plans.firstIndex(where: { $0.id == planId }) else {
            return resolve(next, now: now)
        }
        let today = calendar.startOfDay(now)
        let days = max(1, additionalDays)
        next.plans[idx].targetDate = calendar.date(byAddingDays: days, to: today)
        next.plans[idx].plannedDays = days
        next.plans[idx].status = .active
        next.plans[idx].recalculated = true
        let remaining = next.plans[idx].remainingCents
        let updatedDaily = max(1, (remaining + days - 1) / days)
        next.plans[idx].plannedDailyCents = updatedDaily
        next.plans[idx].dailyReserveCents = next.plans[idx].deductionMode == .fixed
            ? min(updatedDaily, remaining)
            : 0
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    public func completeBuyPlan(
        _ state: YoyuState,
        planId: UUID,
        now: Date = Date()
    ) -> (resolution: YoyuResolution, createdItem: OwnedItem?) {
        var next = resolve(state, now: now).state
        guard let idx = next.plans.firstIndex(where: { $0.id == planId }) else {
            return (resolve(next, now: now), nil)
        }
        let plan = next.plans.remove(at: idx)
        let shortfall = plan.remainingCents
        next.cycle.currentBalanceCents = max(0, next.cycle.currentBalanceCents - shortfall)

        let item = OwnedItem(
            title: plan.title,
            priceCents: plan.targetCents,
            purchaseDate: calendar.startOfDay(now),
            coverTheme: plan.coverTheme,
            thumbnailFileName: plan.thumbnailFileName
        )
        next.ownedItems.insert(item, at: 0)

        next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
            balanceCents: todayStartingBalanceCents(for: next.cycle),
            today: now,
            payday: next.cycle.paydayDate,
            calendar: calendar
        )
        next.cycle.updatedAt = now
        return (resolve(next, now: now), item)
    }

    public func deletePlan(
        _ state: YoyuState,
        planId: UUID,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        guard let idx = next.plans.firstIndex(where: { $0.id == planId }) else {
            return resolve(next, now: now)
        }
        let removed = next.plans.remove(at: idx)
        if let last = removed.lastDeductedDate, calendar.isSameDay(last, now) {
            let refundToday = min(next.cycle.todayPlanDeductedCents, removed.todayDeductedCents)
            next.cycle.todayPlanDeductedCents = max(0, next.cycle.todayPlanDeductedCents - refundToday)
        }
        next.cycle.currentBalanceCents += removed.savedCents
        next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
            balanceCents: todayStartingBalanceCents(for: next.cycle),
            today: now,
            payday: next.cycle.paydayDate,
            calendar: calendar
        )
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    // MARK: - Owned Items (Plan A: Never affects cashflow / today's budget)

    public func saveOwnedItem(
        _ state: YoyuState,
        id: UUID?,
        newItemId: UUID = UUID(),
        title: String,
        priceCents: Int,
        purchaseDate: Date,
        coverTheme: CoverTheme? = nil,
        thumbnailFileName: String? = nil,
        now: Date = Date()
    ) -> YoyuResolution {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, priceCents > 0 else { return resolve(state, now: now) }

        var next = state
        let clampedDate = min(calendar.startOfDay(purchaseDate), calendar.startOfDay(now))
        if let id, let idx = next.ownedItems.firstIndex(where: { $0.id == id }) {
            next.ownedItems[idx].title = trimmed
            next.ownedItems[idx].priceCents = priceCents
            next.ownedItems[idx].purchaseDate = clampedDate
            if let coverTheme { next.ownedItems[idx].coverTheme = coverTheme }
            next.ownedItems[idx].thumbnailFileName = thumbnailFileName
        } else {
            let item = OwnedItem(
                id: newItemId,
                title: trimmed,
                priceCents: priceCents,
                purchaseDate: clampedDate,
                coverTheme: coverTheme ?? CoverTheme.infer(from: trimmed),
                thumbnailFileName: thumbnailFileName
            )
            next.ownedItems.insert(item, at: 0)
        }
        return resolve(next, now: now)
    }

    public func deleteOwnedItem(
        _ state: YoyuState,
        itemId: UUID,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = state
        next.ownedItems.removeAll { $0.id == itemId }
        return resolve(next, now: now)
    }

    public func attachOwnedItemThumbnail(
        _ state: YoyuState,
        itemId: UUID,
        thumbnailFileName: String,
        now: Date = Date()
    ) -> YoyuResolution? {
        guard !thumbnailFileName.isEmpty,
              var next = Optional(state),
              let idx = next.ownedItems.firstIndex(where: { $0.id == itemId }),
              next.ownedItems[idx].thumbnailFileName == nil else {
            return nil
        }
        next.ownedItems[idx].thumbnailFileName = thumbnailFileName
        return resolve(next, now: now)
    }

    // MARK: - First-Run Setup & Cycle Calibration

    public func completeSetup(
        _ state: YoyuState,
        initialBalanceCents: Int,
        startDate: Date,
        payday: Date,
        now: Date = Date()
    ) -> YoyuResolution {
        let today = calendar.startOfDay(now)
        let startDay = calendar.startOfDay(startDate)
        let rawPayday = calendar.startOfDay(payday)
        let minPayday = calendar.date(byAddingDays: 1, to: startDay)
        let paydayDay = rawPayday > startDay ? rawPayday : minPayday
        let anchorDate = max(today, startDay)
        let month = calendar.calendar.component(.month, from: paydayDay)
        let safeBalance = max(0, initialBalanceCents)

        let cycle = BudgetCycleState(
            cycleName: "\(month)月周期",
            currentBalanceCents: safeBalance,
            cycleStartDate: startDay,
            paydayDate: paydayDay,
            paydayAnchorDay: calendar.anchorDay(for: paydayDay),
            dailyAnchorDate: anchorDate,
            dailyBudgetAnchorCents: Self.computeDailyAnchorCents(
                balanceCents: safeBalance,
                today: anchorDate,
                payday: paydayDay,
                calendar: calendar
            ),
            todaySpentCents: 0,
            updatedAt: now
        )

        var next = state
        next.isConfigured = true
        next.cycle = cycle
        return resolve(next, now: now)
    }

    public func updateCycleSettings(
        _ state: YoyuState,
        balanceCents: Int,
        daysUntilPayday: Int,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        let today = calendar.startOfDay(now)
        let days = max(1, daysUntilPayday)
        let newPayday = calendar.date(byAddingDays: days, to: today)
        let month = calendar.calendar.component(.month, from: newPayday)

        next.cycle.currentBalanceCents = max(0, balanceCents)
        next.cycle.paydayDate = newPayday
        next.cycle.paydayAnchorDay = calendar.anchorDay(for: newPayday)
        next.cycle.cycleName = "\(month)月周期"
        next.cycle.dailyAnchorDate = today
        next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
            balanceCents: todayStartingBalanceCents(for: next.cycle),
            today: today,
            payday: newPayday,
            calendar: calendar
        )
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }

    /// Calibrates the current cycle's remaining balance while keeping the cycle's payday anchor locked.
    public func calibrateBalance(
        _ state: YoyuState,
        balanceCents: Int,
        now: Date = Date()
    ) -> YoyuResolution {
        var next = resolve(state, now: now).state
        let today = calendar.startOfDay(now)
        let anchorDay = max(today, calendar.startOfDay(next.cycle.cycleStartDate))

        next.cycle.currentBalanceCents = max(0, balanceCents)
        next.cycle.dailyAnchorDate = anchorDay
        next.cycle.dailyBudgetAnchorCents = Self.computeDailyAnchorCents(
            balanceCents: todayStartingBalanceCents(for: next.cycle),
            today: anchorDay,
            payday: next.cycle.paydayDate,
            calendar: calendar
        )
        next.cycle.updatedAt = now
        return resolve(next, now: now)
    }
}
