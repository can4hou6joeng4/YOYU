import Foundation
import Testing
@testable import YoyuCore

@Suite("6步心愿预留闭环与方案A极简已有物品")
struct LedgerAndWishFlowTests {
    private let calendar = BudgetCalendar()
    private let resolver = BudgetResolver()

    private func makeDate(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var comps = DateComponents()
        comps.timeZone = BudgetCalendar.fixedTimeZone
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 10
        return calendar.calendar.date(from: comps)!
    }

    @Test("心愿预留：新建、次日重算、到期延后、删除退回与买入转入已有物品")
    func wishPlanFullLifecycle() {
        let day1 = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: day1, calendar: calendar)

        // Create a 10-day plan for ¥1,000 -> daily reserve ¥100
        let created = resolver.createPlan(
            seed,
            title: "机械键盘",
            targetCents: 100_000,
            plannedDays: 10,
            now: day1
        )
        let newPlan = created.state.plans.first!
        #expect(newPlan.dailyReserveCents == 10_000)
        #expect(newPlan.coverTheme == .keyboard)
        #expect(created.snapshot.dailyWishReserveCents == 20_000)

        // Simulate overspending day1 so day1 allowance = 0 -> day2 reserve must recalculate upward (100_000 / 9 = 11_112)
        let overspent = resolver.addRecord(
            created.state,
            type: .expense,
            category: "购物",
            note: "大额支出",
            amountCents: 40_000,
            affectsToday: true,
            now: day1
        )
        let day2 = calendar.date(byAddingDays: 1, to: day1)
        let resolvedDay2 = resolver.resolve(overspent.state, now: day2)
        let recalcPlan = resolvedDay2.state.plans.first { $0.id == newPlan.id }!
        #expect(recalcPlan.recalculated)
        #expect(recalcPlan.dailyReserveCents == (100_000 + 8) / 9)

        // Advance past deadline with insufficient remaining funds -> plan expires to .overdue -> test postpone
        let drained = resolver.updateCycleSettings(
            created.state,
            balanceCents: 1_000,
            daysUntilPayday: 14,
            now: day1
        )
        let day11 = calendar.date(byAddingDays: 10, to: day1)
        let expired = resolver.resolve(drained.state, now: day11)
        let overduePlan = expired.state.plans.first { $0.id == newPlan.id }!
        #expect(overduePlan.status == .overdue)
        #expect(expired.snapshot.overduePlanCount >= 1)

        let postponed = resolver.postponePlan(expired.state, planId: newPlan.id, additionalDays: 7, now: day11)
        let activeAgain = postponed.state.plans.first { $0.id == newPlan.id }!
        #expect(activeAgain.status == .active)
        #expect(BudgetResolver.remainingDays(for: activeAgain, on: day11, calendar: calendar) == 7)

        // Replenish balance & complete purchase -> converts into OwnedItem & deducts exact shortfall
        let replenished = resolver.updateCycleSettings(postponed.state, balanceCents: 200_000, daysUntilPayday: 14, now: day11)
        let activeForBuy = replenished.state.plans.first { $0.id == newPlan.id }!
        let beforeBuyBal = replenished.snapshot.currentBalanceCents
        let bought = resolver.completeBuyPlan(replenished.state, planId: newPlan.id, now: day11)
        #expect(bought.createdItem?.title == "机械键盘")
        #expect(bought.createdItem?.priceCents == 100_000)
        #expect(bought.resolution.state.plans.allSatisfy { $0.id != newPlan.id })
        #expect(bought.resolution.snapshot.currentBalanceCents == beforeBuyBal - activeForBuy.remainingCents)

        // Test deletePlan refunds savedCents back to balance
        let skiPlan = seed.plans.first!
        let deletedPlan = resolver.deletePlan(seed, planId: skiPlan.id, now: day1)
        #expect(deletedPlan.snapshot.currentBalanceCents == seed.cycle.currentBalanceCents + skiPlan.savedCents)
    }

    @Test("方案A与方向3：已有物品录入无论日期均不扣减余额，且按自然日自动摊薄每日成本")
    func ownedItemPlanAAndDynamicDailyCost() {
        let day1 = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: day1, calendar: calendar)

        // Add new item on TODAY's date (¥100) -> MUST NOT deduct balance or todaySpent!
        let afterAddToday = resolver.saveOwnedItem(
            seed,
            id: nil,
            title: "无线鼠标",
            priceCents: 10_000,
            purchaseDate: day1,
            now: day1
        )
        #expect(afterAddToday.snapshot.currentBalanceCents == seed.cycle.currentBalanceCents)
        #expect(afterAddToday.snapshot.todaySpentCents == seed.cycle.todaySpentCents)
        #expect(afterAddToday.state.records.count == seed.records.count)

        let mouse = afterAddToday.state.ownedItems.first!
        #expect(mouse.holdingDays(on: day1, calendar: calendar) == 1)
        #expect(mouse.dailyCostCents(on: day1, calendar: calendar) == 10_000)

        // Next day -> holdingDays becomes 2, dailyCost automatically drops to ¥50.00 (5_000)
        let day2 = calendar.date(byAddingDays: 1, to: day1)
        #expect(mouse.holdingDays(on: day2, calendar: calendar) == 2)
        #expect(mouse.dailyCostCents(on: day2, calendar: calendar) == 5_000)

        // Day 10 -> holdingDays becomes 10, dailyCost drops to ¥10.00 (1_000)
        let day10 = calendar.date(byAddingDays: 9, to: day1)
        #expect(mouse.holdingDays(on: day10, calendar: calendar) == 10)
        #expect(mouse.holdingDurationText(on: day10, calendar: calendar) == "10 天")
        #expect(mouse.dailyCostCents(on: day10, calendar: calendar) == 1_000)

        // Under 1 year boundary (365 days) -> still displays days
        let day365 = makeDate(2027, 12, 1)
        #expect(mouse.holdingDurationText(on: day365, calendar: calendar) == "365 天")

        // >= 1 year -> omits zero months/days cleanly ("1年", "1年1天", "1年2个月", "1年2个月15天")
        let exactYear = makeDate(2027, 12, 2)
        #expect(mouse.holdingDurationText(on: exactYear, calendar: calendar) == "1年")

        let yearAndDays = makeDate(2027, 12, 7)
        #expect(mouse.holdingDurationText(on: yearAndDays, calendar: calendar) == "1年5天")

        let yearAndMonths = makeDate(2028, 2, 2)
        #expect(mouse.holdingDurationText(on: yearAndMonths, calendar: calendar) == "1年2个月")

        let overYear = makeDate(2028, 2, 17)
        #expect(mouse.holdingDurationText(on: overYear, calendar: calendar) == "1年2个月15天")

        // Leap year 2024: Dec 31 is still < 1 calendar year -> days; Jan 1 2025 -> 1年
        let leapItem = OwnedItem(title: "旧相机", priceCents: 100_000, purchaseDate: makeDate(2024, 1, 1))
        #expect(leapItem.holdingDurationText(on: makeDate(2024, 12, 31), calendar: calendar) == "366 天")
        #expect(leapItem.holdingDurationText(on: makeDate(2025, 1, 1), calendar: calendar) == "1年")
    }

    @Test("存钱计划：每日金额测算完成时间、全额划扣/定额划扣与日终剩余划扣")
    func savingsPlanDailyAmountAndDeductionModes() {
        let day1 = makeDate(2026, 12, 2)
        let empty = YoyuSeedData.makeEmpty(now: day1, calendar: calendar)
        let setup = resolver.completeSetup(
            empty,
            initialBalanceCents: 300_000, // ¥3,000 over 10 days -> ¥300/day
            startDate: day1,
            payday: calendar.date(byAddingDays: 10, to: day1),
            now: day1
        )

        // 1. Fixed daily saving plan: ¥1,000 target at ¥50/day -> 20 days
        let fixedCreated = resolver.createPlan(
            setup.state,
            title: "降噪耳机",
            targetCents: 100_000,
            plannedDailyCents: 5_000,
            deductionMode: .fixed,
            now: day1
        )
        let fixedPlan = fixedCreated.state.plans.first!
        #expect(fixedPlan.deductionMode == .fixed)
        #expect(fixedPlan.plannedDailyCents == 5_000)
        #expect(fixedPlan.dailyReserveCents == 5_000)
        #expect(fixedPlan.estimatedDays() == 20)
        #expect(fixedCreated.snapshot.todayAvailableCents == 25_000) // 30_000 - 5_000

        // 2. Manual fixed deduction from today's remaining (¥100)
        let afterManualFixed = resolver.deductFromTodayAvailable(
            fixedCreated.state,
            planId: fixedPlan.id,
            mode: .fixed,
            fixedAmountCents: 10_000,
            now: day1
        )
        #expect(afterManualFixed.deductedCents == 10_000)
        let updatedFixed = afterManualFixed.resolution.state.plans.first { $0.id == fixedPlan.id }!
        #expect(updatedFixed.savedCents == 10_000)
        #expect(updatedFixed.estimatedDays() == 18) // remaining 90_000 / 5_000 = 18 days
        #expect(afterManualFixed.resolution.snapshot.todayPlanDeductedCents == 10_000)
        #expect(afterManualFixed.resolution.snapshot.todayAvailableCents == 15_000)

        // 3. Full-remaining plan: create & test manual full sweep + day rollover full sweep
        let fullCreated = resolver.createPlan(
            setup.state,
            title: "相机镜头",
            targetCents: 100_000,
            plannedDailyCents: 10_000,
            deductionMode: .fullRemaining,
            now: day1
        )
        let fullPlan = fullCreated.state.plans.first!
        #expect(fullPlan.deductionMode == .fullRemaining)
        #expect(fullPlan.dailyReserveCents == 0)
        #expect(fullPlan.estimatedDays() == 10)
        #expect(fullCreated.snapshot.todayAvailableCents == 30_000)

        // Spend ¥80 today -> remaining ¥220, sweep full remaining at day rollover
        let spent = resolver.addRecord(
            fullCreated.state,
            type: .expense,
            category: "",
            note: "午餐",
            amountCents: 8_000,
            affectsToday: true,
            now: day1
        )
        let day2 = calendar.date(byAddingDays: 1, to: day1)
        let afterRollover = resolver.resolve(spent.state, now: day2)
        let settledFull = afterRollover.state.plans.first { $0.id == fullPlan.id }!
        #expect(settledFull.savedCents == 22_000) // full remaining ¥220 swept into savings plan
        #expect(afterRollover.snapshot.currentBalanceCents == 300_000 - 8_000 - 22_000)

        // Manual full sweep on day2
        let day2Avail = afterRollover.snapshot.todayAvailableCents
        let manualFull = resolver.deductFromTodayAvailable(
            afterRollover.state,
            planId: fullPlan.id,
            mode: .fullRemaining,
            now: day2
        )
        #expect(manualFull.deductedCents == day2Avail)
        #expect(manualFull.resolution.snapshot.todayAvailableCents == 0)
    }

    @Test("记一笔默认空标签与后续编辑自定义/清空标签")
    func optionalEmptyTagAndEditRecordTag() {
        let day1 = makeDate(2026, 12, 2)
        let empty = YoyuSeedData.makeEmpty(now: day1, calendar: calendar)
        let setup = resolver.completeSetup(
            empty,
            initialBalanceCents: 100_000,
            startDate: day1,
            payday: calendar.date(byAddingDays: 10, to: day1),
            now: day1
        )

        // Add record with empty tag and empty note
        let added = resolver.addRecord(
            setup.state,
            type: .expense,
            category: "",
            note: "",
            amountCents: 3_500,
            now: day1
        )
        let rec = added.state.records.first!
        #expect(rec.category.isEmpty)
        #expect(!rec.hasTag)
        #expect(rec.displayPrimaryText == "支出")

        // Edit tag to a custom tag -> stored in record.category & state.customTags
        let tagged = resolver.updateRecordTag(added.state, recordId: rec.id, category: "咖啡", now: day1)
        let taggedRec = tagged.state.records.first { $0.id == rec.id }!
        #expect(taggedRec.category == "咖啡")
        #expect(taggedRec.hasTag)
        #expect(taggedRec.displayPrimaryText == "咖啡")
        #expect(tagged.state.customTags.contains("咖啡"))
        #expect(tagged.snapshot.todaySpentCents == 3_500) // amount unchanged

        // Clear tag back to empty
        let cleared = resolver.updateRecordTag(tagged.state, recordId: rec.id, category: "", now: day1)
        let clearedRec = cleared.state.records.first { $0.id == rec.id }!
        #expect(clearedRec.category.isEmpty)
        #expect(clearedRec.displayPrimaryText == "支出")

        // Income custom tags remain isolated from expense custom tags, and note matching tag is preserved when old tag was empty
        let noteAdded = resolver.addRecord(
            cleared.state,
            type: .income,
            category: "",
            note: "奖金",
            amountCents: 20_000,
            now: day1
        )
        let incomeRec = noteAdded.state.records.first!
        let taggedIncome = resolver.updateRecordTag(noteAdded.state, recordId: incomeRec.id, category: "奖金", now: day1)
        let untaggedIncome = resolver.updateRecordTag(taggedIncome.state, recordId: incomeRec.id, category: "", now: day1)
        #expect(untaggedIncome.state.records.first { $0.id == incomeRec.id }?.note == "奖金")
        #expect(!untaggedIncome.state.customTags.contains("奖金"))

        // Legacy record where note duplicated category ("餐饮" / "餐饮") should clear phantom note on retag or explicit clear
        let legacyState = YoyuState(
            isConfigured: true,
            cycle: untaggedIncome.state.cycle,
            records: [TransactionRecord(type: .expense, category: "餐饮", note: "餐饮", amountCents: 389, createdAt: day1)],
            plans: [],
            ownedItems: []
        )
        let legacyID = legacyState.records.first!.id
        let retaggedLegacy = resolver.updateRecordTag(legacyState, recordId: legacyID, category: "咖啡", now: day1)
        let retaggedRec = retaggedLegacy.state.records.first { $0.id == legacyID }!
        #expect(retaggedRec.category == "咖啡")
        #expect(retaggedRec.note.isEmpty)
        #expect(!retaggedRec.hasCustomNote)

        let clearedLegacy = resolver.updateRecordTag(legacyState, recordId: legacyID, category: "", note: "", now: day1)
        let clearedLegacyRec = clearedLegacy.state.records.first { $0.id == legacyID }!
        #expect(clearedLegacyRec.category.isEmpty)
        #expect(clearedLegacyRec.note.isEmpty)
        #expect(clearedLegacyRec.displayPrimaryText == "支出")

        // Deleting a custom tag removes it from saved customTags without altering existing records
        #expect(retaggedLegacy.state.customTags.contains("咖啡"))
        let deletedTagState = resolver.deleteCustomTag(retaggedLegacy.state, tag: "咖啡", type: .expense, now: day1)
        #expect(!deletedTagState.state.customTags.contains("咖啡"))
        #expect(!deletedTagState.state.availableTags(for: .expense).contains("咖啡"))
        #expect(deletedTagState.state.records.first { $0.id == legacyID }?.category == "咖啡")

        // Deleting a preset tag hides it from availableTags, and re-using it restores it cleanly
        #expect(deletedTagState.state.availableTags(for: .expense).contains("日用"))
        let deletedPreset = resolver.deleteCustomTag(deletedTagState.state, tag: "日用", type: .expense, now: day1)
        #expect(deletedPreset.state.hiddenExpensePresetTags.contains("日用"))
        #expect(!deletedPreset.state.availableTags(for: .expense).contains("日用"))
        let restoredPreset = resolver.addRecord(
            deletedPreset.state,
            type: .expense,
            category: "日用",
            note: "",
            amountCents: 1_200,
            now: day1
        )
        #expect(!restoredPreset.state.hiddenExpensePresetTags.contains("日用"))
        #expect(restoredPreset.state.availableTags(for: .expense).contains("日用"))
    }

    @Test("调低存钱计划目标退回超额资金、全额计划跨日不逾期与待开始期间余额校准")
    func planShrinkRefundFullPlanRolloverAndPendingCalibration() {
        let day1 = makeDate(2026, 12, 2)
        let futureStart = calendar.date(byAddingDays: 2, to: day1)
        let futurePayday = calendar.date(byAddingDays: 12, to: day1)
        let empty = YoyuSeedData.makeEmpty(now: day1, calendar: calendar)

        // Pending calibration keeps startDay -> payday anchor (10 days)
        let pendingSetup = resolver.completeSetup(
            empty,
            initialBalanceCents: 100_000,
            startDate: futureStart,
            payday: futurePayday,
            now: day1
        )
        let pendingCalibrated = resolver.calibrateBalance(pendingSetup.state, balanceCents: 200_000, now: day1)
        let activeOnStart = resolver.resolve(pendingCalibrated.state, now: futureStart)
        #expect(activeOnStart.snapshot.dailyBudgetCents == 20_000)

        // Create plan & deduct ¥200 today, then shrink target to ¥100 -> excess ¥100 must refund cleanly
        let created = resolver.createPlan(
            activeOnStart.state,
            title: "键盘",
            targetCents: 30_000,
            plannedDailyCents: 10_000,
            deductionMode: .fixed,
            now: futureStart
        )
        let plan = created.state.plans.first!
        #expect(created.state.cycle.updatedAt == futureStart)

        let afterDeduct = resolver.deductFromTodayAvailable(
            created.state,
            planId: plan.id,
            mode: .fixed,
            fixedAmountCents: 10_000,
            now: futureStart
        )
        let balBeforeShrink = afterDeduct.resolution.snapshot.currentBalanceCents
        let shrunk = resolver.updatePlan(
            afterDeduct.resolution.state,
            planId: plan.id,
            title: "键盘",
            targetCents: 10_000,
            plannedDailyCents: 10_000,
            deductionMode: .fixed,
            now: futureStart
        )
        let shrunkPlan = shrunk.state.plans.first { $0.id == plan.id }!
        #expect(shrunkPlan.savedCents == 10_000)
        #expect(shrunkPlan.status == .ready)
        #expect(shrunk.snapshot.currentBalanceCents == balBeforeShrink)

        // Test shrinking target BELOW savedCents and verifying .fullRemaining never goes .overdue
        let created2 = resolver.createPlan(
            activeOnStart.state,
            title: "耳机",
            targetCents: 150_000,
            plannedDailyCents: 50_000,
            deductionMode: .fullRemaining,
            now: futureStart
        )
        let plan2 = created2.state.plans.first!
        // Initial targetDate is Day 3 (150_000 / 50_000 = 3 days). Advance 5 days -> saved 100_000 < 150_000, stays .active (not .overdue)!
        let dayAfter = calendar.date(byAddingDays: 5, to: futureStart)
        let resolvedLater = resolver.resolve(created2.state, now: dayAfter)
        let fullStillActive = resolvedLater.state.plans.first { $0.id == plan2.id }!
        #expect(fullStillActive.status == .active)
        #expect(fullStillActive.savedCents == 100_000)

        let beforeShrink2 = resolvedLater.snapshot.currentBalanceCents
        let shrunk2 = resolver.updatePlan(
            resolvedLater.state,
            planId: plan2.id,
            title: "耳机",
            targetCents: 50_000,
            plannedDailyCents: 5_000,
            deductionMode: .fullRemaining,
            now: dayAfter
        )
        #expect(shrunk2.snapshot.currentBalanceCents == beforeShrink2 + 50_000)
        #expect(shrunk2.state.plans.first { $0.id == plan2.id }?.status == .ready)
    }

    @Test("快速记账键盘加减表达式输入、00快捷键与等号求值")
    func numericExpressionInputEvaluation() {
        var text = ""
        for key in ["1", "8", "+", "1", "2", ".", "5"] {
            text = NumericExpressionInput.apply(key: key, to: text)
        }
        #expect(text == "18+12.5")
        #expect(NumericExpressionInput.hasOperator(text))
        #expect(NumericExpressionInput.evaluateCents(from: text) == 3_050)

        // Switching trailing operator & subtracting
        text = NumericExpressionInput.apply(key: "-", to: "100+")
        #expect(text == "100-")
        text = NumericExpressionInput.apply(key: "2", to: text)
        text = NumericExpressionInput.apply(key: "0", to: text)
        #expect(NumericExpressionInput.evaluateCents(from: text) == 8_000)

        // '=' collapses expression cleanly
        let collapsed = NumericExpressionInput.apply(key: "=", to: "18+12.5")
        #expect(collapsed == "30.5")
        #expect(!NumericExpressionInput.hasOperator(collapsed))

        // '00' shortcut
        var doubleZero = NumericExpressionInput.apply(key: "5", to: "")
        doubleZero = NumericExpressionInput.apply(key: "00", to: doubleZero)
        #expect(doubleZero == "500")
        #expect(NumericExpressionInput.evaluateCents(from: doubleZero) == 50_000)

        // Clamps negative result to 0
        #expect(NumericExpressionInput.evaluateCents(from: "10-50") == 0)
    }
}
