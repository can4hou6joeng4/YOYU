import Foundation
import Testing
@testable import YoyuCore

@Suite("BudgetResolver 核心公式与收支回滚")
struct BudgetResolverTests {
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

    @Test("今日可用额度公式与消费保持今日基准锚点")
    func dailyAllowanceAndSpendAnchor() {
        let today = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: today, calendar: calendar)
        let initial = resolver.resolve(seed, now: today)

        #expect(initial.snapshot.daysUntilPayday == 14)
        #expect(initial.snapshot.currentBalanceCents == 410_544)
        #expect(initial.snapshot.dailyBudgetCents == 29_900)
        #expect(initial.snapshot.dailyWishReserveCents == 10_000)
        #expect(initial.snapshot.todaySpentCents == 8_150)
        #expect(initial.snapshot.todayAvailableCents == 11_750) // 29900 - 10000 - 8150

        let afterSpend = resolver.addRecord(
            initial.state,
            type: .expense,
            category: "饮品",
            note: "乌龙拿铁",
            amountCents: 2_850,
            affectsToday: true,
            now: today
        )
        #expect(afterSpend.snapshot.dailyBudgetCents == 29_900)
        #expect(afterSpend.snapshot.currentBalanceCents == 407_694)
        #expect(afterSpend.snapshot.todayAvailableCents == 8_900)
    }

    @Test("退款与删除流水均正确回滚可用余额与今日额度")
    func refundAndDeleteRecordRollback() {
        let today = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: today, calendar: calendar)
        let added = resolver.addRecord(
            seed,
            type: .expense,
            category: "购物",
            note: "键盘键帽",
            amountCents: 10_000,
            affectsToday: true,
            now: today
        )
        let recId = added.state.records.first!.id

        let refunded = resolver.refundRecord(added.state, recordId: recId, refundCents: 4_000, now: today)
        #expect(refunded.state.records.first?.netCents == 6_000)
        #expect(refunded.snapshot.todayAvailableCents == 11_750 - 6_000)

        let deleted = resolver.deleteRecord(refunded.state, recordId: recId, now: today)
        #expect(deleted.snapshot.todayAvailableCents == 11_750)
        #expect(deleted.snapshot.currentBalanceCents == 410_544)
    }

    @Test("余额调整与发薪天数更新重算今日可花")
    func balanceOverrideAndPaydayRollover() {
        let today = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: today, calendar: calendar)

        let calibrated = resolver.updateCycleSettings(
            seed,
            balanceCents: 560_000,
            daysUntilPayday: 20,
            now: today
        )
        #expect(calibrated.snapshot.daysUntilPayday == 20)
        #expect(calibrated.snapshot.currentBalanceCents == 560_000)
        // (560_000 + 8_150) / 20 = 28_407.5 -> 28_408
        #expect(calibrated.snapshot.dailyBudgetCents == 28_408)

        let payday = calibrated.state.cycle.paydayDate
        let rolled = resolver.resolve(calibrated.state, now: payday)
        #expect(calendar.isSameDay(rolled.snapshot.cycleStartDate, payday))
        #expect(rolled.snapshot.todaySpentCents == 0)
        #expect(rolled.snapshot.paydayDate > payday)
    }

    @Test("周期余额校准保持发薪日锁定并重算今日可花")
    func balanceCalibrationLocksPaydayAnchor() {
        let today = makeDate(2026, 12, 2)
        let seed = YoyuSeedData.makeDefault(now: today, calendar: calendar)
        let originalPayday = seed.cycle.paydayDate
        let originalAnchorDay = seed.cycle.paydayAnchorDay
        let originalCycleName = seed.cycle.cycleName

        let calibrated = resolver.calibrateBalance(seed, balanceCents: 620_000, now: today)
        #expect(calendar.isSameDay(calibrated.state.cycle.paydayDate, originalPayday))
        #expect(calibrated.state.cycle.paydayAnchorDay == originalAnchorDay)
        #expect(calibrated.state.cycle.cycleName == originalCycleName)
        #expect(calibrated.snapshot.currentBalanceCents == 620_000)
        #expect(calibrated.snapshot.dailyBudgetCents > 0)
    }

    @Test("首次空白引导、未来起始日待开始与激活计算")
    func firstRunSetupAndPendingPhase() {
        let today = makeDate(2026, 12, 2)
        let empty = YoyuSeedData.makeEmpty(now: today, calendar: calendar)
        let unconfigured = resolver.resolve(empty, now: today)
        #expect(!unconfigured.state.isConfigured)
        #expect(unconfigured.snapshot.displayState == .unconfigured)
        #expect(unconfigured.state.records.isEmpty)
        #expect(unconfigured.state.plans.isEmpty)
        #expect(unconfigured.state.ownedItems.isEmpty)

        // Start 2 days in the future -> 10-day cycle -> pending countdown + projected ¥100/day
        let futureStart = calendar.date(byAddingDays: 2, to: today)
        let futurePayday = calendar.date(byAddingDays: 12, to: today)
        let pendingRes = resolver.completeSetup(
            empty,
            initialBalanceCents: 100_000,
            startDate: futureStart,
            payday: futurePayday,
            now: today
        )
        #expect(pendingRes.state.isConfigured)
        #expect(pendingRes.snapshot.displayState == .pending)
        #expect(pendingRes.snapshot.daysUntilStart == 2)
        #expect(pendingRes.snapshot.todayAvailableCents == 10_000)

        // On start day -> automatically becomes active .available
        let activeRes = resolver.resolve(pendingRes.state, now: futureStart)
        #expect(activeRes.snapshot.displayState == .available)
        #expect(activeRes.snapshot.daysUntilPayday == 10)
        #expect(activeRes.snapshot.todayAvailableCents == 10_000)
    }

    @Test("金额解析与格式化")
    func moneyParserAndFormatter() {
        #expect(MoneyParser.cents(from: "28.5") == 2_850)
        #expect(MoneyParser.cents(from: "¥1,279") == 127_900)
        #expect(MoneyParser.cents(from: "12.345") == nil)
        #expect(MoneyFormatter.currency(cents: 836) == "¥8.36")
        #expect(MoneyFormatter.wholeOrCurrency(cents: 127_900) == "¥1,279")

        var draft = ""
        for k in [".", "5", "2", "9"] {
            draft = NumericAmountInput.apply(key: k, to: draft)
        }
        #expect(draft == "0.52")
        #expect(NumericAmountInput.cents(from: draft) == 52)
        draft = NumericAmountInput.apply(key: "⌫", to: draft)
        #expect(draft == "0.5")
    }
}
