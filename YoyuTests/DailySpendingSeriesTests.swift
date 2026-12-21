import Foundation
import Testing
@testable import YoyuCore

struct DailySpendingSeriesTests {
    private let cal = BudgetCalendar()

    private func shanghaiDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        var comps = DateComponents()
        comps.calendar = cal.calendar
        comps.timeZone = BudgetCalendar.fixedTimeZone
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        return cal.calendar.date(from: comps)!
    }

    private func makeCycle(
        cycleName: String,
        cycleStartDate: Date,
        paydayDate: Date,
        currentBalanceCents: Int
    ) -> BudgetCycleState {
        BudgetCycleState(
            cycleName: cycleName,
            currentBalanceCents: currentBalanceCents,
            cycleStartDate: cycleStartDate,
            paydayDate: paydayDate,
            paydayAnchorDay: cal.calendar.component(.day, from: paydayDate),
            dailyAnchorDate: cycleStartDate,
            dailyBudgetAnchorCents: 0,
            todaySpentCents: 0,
            updatedAt: cycleStartDate
        )
    }

    @Test("按上海自然日聚合本周期净支出，退款回写原记账日并排除收入")
    func aggregatesNetExpensesAndExcludesIncome() {
        let cycle = makeCycle(
            cycleName: "12月",
            cycleStartDate: shanghaiDate(2026, 12, 1, hour: 0),
            paydayDate: shanghaiDate(2027, 1, 1, hour: 0),
            currentBalanceCents: 280_000
        )
        let now = shanghaiDate(2026, 12, 10, hour: 21)

        let records: [TransactionRecord] = [
            // 12月4日支出 50 元，退款 20 元 -> 净 30 元
            TransactionRecord(type: .expense, category: "餐饮", amountCents: 5_000, refundedCents: 2_000, createdAt: shanghaiDate(2026, 12, 4, hour: 13)),
            // 12月4日再记一笔 15 元 -> 12月4日合计 45 元
            TransactionRecord(type: .expense, category: "饮品", amountCents: 1_500, createdAt: shanghaiDate(2026, 12, 4, hour: 23)),
            // 12月10日收入 100 元 -> 必须排除
            TransactionRecord(type: .income, category: "奖金", amountCents: 10_000, createdAt: shanghaiDate(2026, 12, 10, hour: 9)),
            // 12月10日支出 28.5 元
            TransactionRecord(type: .expense, category: "餐饮", amountCents: 2_850, createdAt: shanghaiDate(2026, 12, 10, hour: 12)),
            // 周期前记录 11月28日 -> 必须排除
            TransactionRecord(type: .expense, category: "购物", amountCents: 9_900, createdAt: shanghaiDate(2026, 11, 28, hour: 15)),
            // 12月2日支出 60 元（超出近 7 天窗口 12/4~12/10，但计入本周期总支出）
            TransactionRecord(type: .expense, category: "出行", amountCents: 6_000, createdAt: shanghaiDate(2026, 12, 2, hour: 10)),
        ]

        let sevenDay = DailySpendingSeriesBuilder.build(
            records: records,
            cycle: cycle,
            range: .sevenDays,
            now: now,
            calendar: cal
        )

        #expect(sevenDay.points.count == 7)
        #expect(sevenDay.points.first?.day == shanghaiDate(2026, 12, 4, hour: 0))
        #expect(sevenDay.points.last?.day == shanghaiDate(2026, 12, 10, hour: 0))
        #expect(sevenDay.points.first?.netExpenseCents == 4_500)
        #expect(sevenDay.points.first?.expenseRecordCount == 2)
        #expect(sevenDay.points.last?.netExpenseCents == 2_850)
        #expect(sevenDay.totalNetExpenseCents == 7_350)
        #expect(sevenDay.activeDaysCount == 2)
        #expect(sevenDay.maxDayExpenseCents == 4_500)
        #expect(sevenDay.cycleElapsedDays == 10)
        #expect(sevenDay.cycleTotalExpenseCents == 13_350)
        #expect(sevenDay.averagePerElapsedDayCents == 1_335)

        let fullCycle = DailySpendingSeriesBuilder.build(
            records: records,
            cycle: cycle,
            range: .fullCycle,
            now: now,
            calendar: cal
        )
        #expect(fullCycle.points.count == 10)
        #expect(fullCycle.totalNetExpenseCents == 13_350)
        #expect(fullCycle.activeDaysCount == 3)
    }

    @Test("上海午夜按 UTC 时间戳正确分桶，全额退款日保持零支出")
    func bucketsAcrossShanghaiMidnight() {
        let cycle = makeCycle(
            cycleName: "12月",
            cycleStartDate: shanghaiDate(2026, 12, 1, hour: 0),
            paydayDate: shanghaiDate(2027, 1, 1, hour: 0),
            currentBalanceCents: 300_000
        )
        let formatter = ISO8601DateFormatter()
        let records = [
            TransactionRecord(type: .expense, category: "", amountCents: 100, createdAt: formatter.date(from: "2026-12-03T15:59:59Z")!),
            TransactionRecord(type: .expense, category: "", amountCents: 200, createdAt: formatter.date(from: "2026-12-03T16:00:00Z")!),
            TransactionRecord(type: .expense, category: "", amountCents: 300, refundedCents: 300, createdAt: shanghaiDate(2026, 12, 2))
        ]
        let series = DailySpendingSeriesBuilder.build(records: records, cycle: cycle, range: .fullCycle, now: shanghaiDate(2026, 12, 4), calendar: cal)
        #expect(series.points[1].netExpenseCents == 0)
        #expect(series.points[1].expenseRecordCount == 0)
        #expect(series.points[2].netExpenseCents == 100)
        #expect(series.points[3].netExpenseCents == 200)
        #expect(series.activeDaysCount == 2)
        #expect(series.totalNetExpenseCents == 300)
    }

    @Test("14 天窗口截止发薪前一天，排除发薪日及未来记录")
    func fourteenDaysStopBeforePayday() {
        let cycle = makeCycle(
            cycleName: "12月",
            cycleStartDate: shanghaiDate(2026, 12, 1, hour: 0),
            paydayDate: shanghaiDate(2026, 12, 20, hour: 0),
            currentBalanceCents: 300_000
        )
        let records = [
            TransactionRecord(type: .expense, category: "", amountCents: 100, createdAt: shanghaiDate(2026, 12, 5)),
            TransactionRecord(type: .expense, category: "", amountCents: 200, createdAt: shanghaiDate(2026, 12, 6)),
            TransactionRecord(type: .expense, category: "", amountCents: 300, createdAt: shanghaiDate(2026, 12, 19)),
            TransactionRecord(type: .expense, category: "", amountCents: 400, createdAt: shanghaiDate(2026, 12, 20)),
            TransactionRecord(type: .expense, category: "", amountCents: 500, createdAt: shanghaiDate(2026, 12, 21))
        ]
        let series = DailySpendingSeriesBuilder.build(records: records, cycle: cycle, range: .fourteenDays, now: shanghaiDate(2026, 12, 22), calendar: cal)
        #expect(series.points.count == 14)
        #expect(series.points.first?.day == shanghaiDate(2026, 12, 6, hour: 0))
        #expect(series.points.last?.day == shanghaiDate(2026, 12, 19, hour: 0))
        #expect(series.totalNetExpenseCents == 500)
        #expect(series.cycleTotalExpenseCents == 600)
        #expect(series.cycleElapsedDays == 19)
    }

    @Test("待开始周期返回空点列且不捏造历史记录")
    func pendingCycleReturnsEmptyPoints() {
        let cycle = makeCycle(
            cycleName: "1月",
            cycleStartDate: shanghaiDate(2026, 12, 15, hour: 0),
            paydayDate: shanghaiDate(2027, 1, 15, hour: 0),
            currentBalanceCents: 300_000
        )
        let now = shanghaiDate(2026, 12, 10, hour: 10)

        let series = DailySpendingSeriesBuilder.build(
            records: [],
            cycle: cycle,
            range: .sevenDays,
            now: now,
            calendar: cal
        )

        #expect(series.points.isEmpty)
        #expect(series.totalNetExpenseCents == 0)
        #expect(series.cycleElapsedDays == 0)
        #expect(!series.hasAnyExpense)
    }

    @Test("周期刚开始不足 7 天时按已过自然日截断窗口")
    func clampsWindowToElapsedCycleDays() {
        let cycle = makeCycle(
            cycleName: "12月",
            cycleStartDate: shanghaiDate(2026, 12, 8, hour: 0),
            paydayDate: shanghaiDate(2027, 1, 8, hour: 0),
            currentBalanceCents: 300_000
        )
        let now = shanghaiDate(2026, 12, 10, hour: 15)

        let series = DailySpendingSeriesBuilder.build(
            records: [],
            cycle: cycle,
            range: .sevenDays,
            now: now,
            calendar: cal
        )

        #expect(series.points.count == 3)
        #expect(series.activeDaysCount == 0)
        #expect(series.cycleElapsedDays == 3)
    }

    @Test("可按发薪日锚点回溯此前历史周期并按完整周期聚合支出趋势")
    func buildsHistoricalCyclesAndAggregatesPreviousCycleSeries() {
        // 当前周期：2026-12-21 ~ 2027-01-21（1月周期）
        let currentCycle = makeCycle(
            cycleName: "1月周期",
            cycleStartDate: shanghaiDate(2026, 12, 21, hour: 0),
            paydayDate: shanghaiDate(2027, 1, 21, hour: 0),
            currentBalanceCents: 300_000
        )
        let records: [TransactionRecord] = [
            // 当前周期支出
            TransactionRecord(type: .expense, category: "餐饮", amountCents: 2_850, createdAt: shanghaiDate(2026, 12, 21, hour: 12)),
            // 上一周期（11/21 ~ 12/20，12月周期）支出与部分退款
            TransactionRecord(type: .expense, category: "餐饮", amountCents: 8_000, refundedCents: 1_500, createdAt: shanghaiDate(2026, 12, 5, hour: 19)),
            TransactionRecord(type: .expense, category: "购物", amountCents: 12_000, createdAt: shanghaiDate(2026, 11, 21, hour: 10)),
            // 再上一周期（10/21 ~ 11/20，11月周期）支出
            TransactionRecord(type: .expense, category: "出行", amountCents: 4_500, createdAt: shanghaiDate(2026, 10, 28, hour: 9)),
            // 收入不计入支出趋势
            TransactionRecord(type: .income, category: "奖金", amountCents: 50_000, createdAt: shanghaiDate(2026, 11, 25, hour: 9)),
        ]

        let cycles = DailySpendingSeriesBuilder.availableCycles(
            records: records,
            currentCycle: currentCycle,
            calendar: cal
        )
        #expect(cycles.count == 3)
        #expect(cycles[0].isCurrent)
        #expect(cycles[0].name == "1月周期")
        #expect(cycles[1].name == "2026年12月周期")
        #expect(cycles[1].startDate == shanghaiDate(2026, 11, 21, hour: 0))
        #expect(cycles[1].paydayDate == shanghaiDate(2026, 12, 21, hour: 0))
        #expect(cycles[2].name == "2026年11月周期")
        #expect(cycles[2].startDate == shanghaiDate(2026, 10, 21, hour: 0))
        #expect(cycles[2].paydayDate == shanghaiDate(2026, 11, 21, hour: 0))

        let prevSeries = DailySpendingSeriesBuilder.build(
            records: records,
            cycleWindow: cycles[1],
            range: .fullCycle,
            now: shanghaiDate(2026, 12, 21, hour: 21),
            calendar: cal
        )
        #expect(prevSeries.points.count == 30)
        #expect(prevSeries.points.first?.day == shanghaiDate(2026, 11, 21, hour: 0))
        #expect(prevSeries.points.last?.day == shanghaiDate(2026, 12, 20, hour: 0))
        #expect(prevSeries.cycleElapsedDays == 30)
        #expect(prevSeries.cycleTotalExpenseCents == 18_500)
        #expect(prevSeries.totalNetExpenseCents == 18_500)
        #expect(prevSeries.cycleActiveDaysCount == 2)
        #expect(prevSeries.cycleMaxDayExpenseCents == 12_000)

        let olderSeries = DailySpendingSeriesBuilder.build(
            records: records,
            cycleWindow: cycles[2],
            range: .fullCycle,
            now: shanghaiDate(2026, 12, 21, hour: 21),
            calendar: cal
        )
        #expect(olderSeries.points.count == 31)
        #expect(olderSeries.cycleTotalExpenseCents == 4_500)
        #expect(olderSeries.cycleActiveDaysCount == 1)
    }

    @Test("没有此前周期支出时仅返回当前周期且月末锚点跨二月回溯准确")
    func handlesNoPriorExpensesAndMonthEndAnchorRollback() {
        let febEndCycle = makeCycle(
            cycleName: "3月周期",
            cycleStartDate: shanghaiDate(2026, 2, 28, hour: 0),
            paydayDate: shanghaiDate(2026, 3, 31, hour: 0),
            currentBalanceCents: 200_000
        )
        let onlyCurrent = DailySpendingSeriesBuilder.availableCycles(
            records: [],
            currentCycle: febEndCycle,
            calendar: cal
        )
        #expect(onlyCurrent.count == 1)
        #expect(onlyCurrent[0].isCurrent)

        let prevPayday = cal.previousPayday(before: shanghaiDate(2026, 3, 31, hour: 0), anchorDay: 31)
        #expect(prevPayday == shanghaiDate(2026, 2, 28, hour: 0))
        let prevPrevPayday = cal.previousPayday(before: prevPayday, anchorDay: 31)
        #expect(prevPrevPayday == shanghaiDate(2026, 1, 31, hour: 0))
    }
}
