import Foundation
import SwiftData
import Testing
@testable import YoyuCore

@Suite("SwiftData 本地持久化、缩略图磁盘存取与 2x2 小组件数据同步")
struct SwiftDataRepositoryTests {
    @Test("首次加载保持纯空无模拟数据，完成引导后可持久化并支持重置清空与 JSON 导出")
    func emptyFirstLaunchPersistAndReset() async throws {
        let container = try YoyuSchema.makeContainer(inMemory: true)
        let repo1 = SwiftDataYoyuRepository(container: container)
        let now = Date()
        let cal = BudgetCalendar()

        let initial = try await repo1.loadState(now: now)
        #expect(!initial.state.isConfigured)
        #expect(initial.state.records.isEmpty)
        #expect(initial.state.plans.isEmpty)
        #expect(initial.state.ownedItems.isEmpty)

        let resolver = BudgetResolver(calendar: cal)
        let setup = resolver.completeSetup(
            initial.state,
            initialBalanceCents: 300_000,
            startDate: now,
            payday: cal.date(byAddingDays: 15, to: now),
            now: now
        )
        let withItem = resolver.saveOwnedItem(
            setup.state,
            id: nil,
            title: "持久化键帽",
            priceCents: 19_900,
            purchaseDate: now,
            now: now
        )
        _ = try await repo1.save(withItem.state, now: now)

        let repo2 = SwiftDataYoyuRepository(container: container)
        let reloaded = try await repo2.loadState(now: now)
        #expect(reloaded.state.isConfigured)
        #expect(reloaded.state.ownedItems.first?.title == "持久化键帽")

        let jsonData = try await repo2.exportJSON(now: now)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? ""
        #expect(jsonString.contains("持久化键帽"))

        let cleared = try await repo2.resetToEmpty(now: now)
        #expect(!cleared.state.isConfigured)
        #expect(cleared.state.ownedItems.isEmpty)
    }

    @Test("本地缩略图文件存取与删除")
    func localThumbnailStoreLifecycle() {
        let sample = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x01, 0x02, 0x03])
        let fileName = LocalThumbnailStore.saveImageData(sample)
        #expect(fileName != nil)

        let loaded = LocalThumbnailStore.loadImageData(fileName: fileName)
        #expect(loaded == sample)

        LocalThumbnailStore.delete(fileName: fileName)
        #expect(LocalThumbnailStore.loadImageData(fileName: fileName) == nil)
    }

    @Test("4x2小组件小数键盘草稿、瞬时扣减与主App幂等对账同步")
    func widgetQuickEntryDecimalAndReconcile() async throws {
        WidgetQuickEntryStore.clearAll()
        let cal = BudgetCalendar()
        let today = Date()
        let resolver = BudgetResolver(calendar: cal)
        let setup = resolver.completeSetup(
            YoyuSeedData.makeEmpty(now: today, calendar: cal),
            initialBalanceCents: 300_000,
            startDate: today,
            payday: cal.date(byAddingDays: 10, to: today),
            now: today
        )
        WidgetSnapshotStore.write(setup.snapshot.widgetPayload)

        _ = WidgetQuickEntryStore.applyKey("2", now: today)
        _ = WidgetQuickEntryStore.applyKey("8", now: today)
        _ = WidgetQuickEntryStore.applyKey(".", now: today)
        _ = WidgetQuickEntryStore.applyKey("5", now: today)
        _ = WidgetQuickEntryStore.applyKey(".", now: today) // ignored second dot
        let pending = WidgetQuickEntryStore.commitDraft(category: "餐饮", now: today)
        #expect(pending?.amountCents == 2_850)
        #expect(pending?.category == "餐饮")

        let effective = WidgetQuickEntryStore.effectiveSnapshot(calendar: cal, now: today)
        #expect(effective.quickState.draftText.isEmpty)
        #expect(effective.payload.todayAvailableCents == setup.snapshot.todayAvailableCents - 2_850)
        #expect(effective.payload.todaySpentCents == 2_850)
        #expect(effective.payload.cycleRemainingCents == setup.snapshot.currentBalanceCents - 2_850)
        #expect(effective.payload.recentRecords.first?.title == "餐饮")
        #expect(effective.payload.recentRecords.first?.amountCents == 2_850)

        // App reconciles pending entries once, ignoring duplicate replay
        let firstSync = resolver.reconcileWidgetEntries(
            setup.state,
            pendingEntries: effective.quickState.pendingEntries,
            now: today
        )
        #expect(firstSync.importedIDs == [pending!.id])
        #expect(firstSync.resolution.snapshot.currentBalanceCents == 300_000 - 2_850)
        #expect(firstSync.resolution.snapshot.todayAvailableCents == setup.snapshot.todayAvailableCents - 2_850)
        #expect(firstSync.resolution.state.records.first?.category == "餐饮")
        #expect(firstSync.resolution.snapshot.recentRecords.first?.title == "餐饮")

        let replay = resolver.reconcileWidgetEntries(
            firstSync.resolution.state,
            pendingEntries: effective.quickState.pendingEntries,
            now: today
        )
        #expect(replay.importedIDs.isEmpty)
        #expect(replay.resolution.state.records.count == 1)

        // Cross-day repository reconciliation replays yesterday's widget expense before settling yesterday's fullRemaining plan
        let container = try YoyuSchema.makeContainer(inMemory: true)
        let repo = SwiftDataYoyuRepository(container: container, resolver: resolver)
        let fullPlanState = resolver.createPlan(
            setup.state,
            title: "全额测试",
            targetCents: 100_000,
            plannedDailyCents: 10_000,
            deductionMode: .fullRemaining,
            now: today
        )
        _ = try await repo.save(fullPlanState.state, now: today)

        let yesterdayEntry = PendingWidgetEntry(amountCents: 5_000, createdAt: today.addingTimeInterval(60))
        let tomorrow = cal.date(byAddingDays: 1, to: today)
        let crossDay = try await repo.loadState(pendingWidgetEntries: [yesterdayEntry], now: tomorrow)
        #expect(crossDay.importedIDs == [yesterdayEntry.id])
        // Day 1 daily was ¥300, spent ¥50 in widget -> fullRemaining sweeps ¥250 (25_000), NOT ¥300!
        #expect(crossDay.resolution.state.plans.first?.savedCents == 25_000)
        #expect(crossDay.resolution.snapshot.todaySpentCents == 0)

        // Cross-day widget effectiveSnapshot advances countdown and ignores yesterday's pending entries on today's remaining
        WidgetSnapshotStore.write(setup.snapshot.widgetPayload)
        WidgetQuickEntryStore.saveState(WidgetQuickEntryState(draftText: "", pendingEntries: [yesterdayEntry], updatedAt: today))
        let nextDayWidget = WidgetQuickEntryStore.effectiveSnapshot(calendar: cal, now: tomorrow)
        #expect(nextDayWidget.payload.daysUntilPayday == setup.snapshot.daysUntilPayday - 1)
        #expect(nextDayWidget.payload.todayAvailableCents == setup.snapshot.todayAvailableCents)

        WidgetQuickEntryStore.clearAll()
    }

    #if canImport(ActivityKit)
    @Test("灵动岛实时活动 ContentState 正确映射快照与桌面直录载荷")
    func liveActivityContentStateMapping() {
        let cal = BudgetCalendar()
        let today = Date()
        let resolver = BudgetResolver(calendar: cal)
        let setup = resolver.completeSetup(
            YoyuSeedData.makeEmpty(now: today, calendar: cal),
            initialBalanceCents: 100_000,
            startDate: today,
            payday: cal.date(byAddingDays: 10, to: today),
            now: today
        )
        let spent = resolver.addRecord(
            setup.state,
            type: .expense,
            category: "饮品",
            note: "美式",
            amountCents: 1_800,
            now: today
        )
        let fromSnap = YoyuBudgetActivityAttributes.ContentState.from(snapshot: spent.snapshot)
        #expect(fromSnap.todayAvailableCents == spent.snapshot.todayAvailableCents)
        #expect(fromSnap.todaySpentCents == 1_800)
        #expect(fromSnap.latestRecordTitle == "美式")
        #expect(fromSnap.latestRecordAmountCents == 1_800)
        #expect(!fromSnap.latestRecordIsIncome)
        #expect(!fromSnap.isOverspent)

        let fromPayload = YoyuBudgetActivityAttributes.ContentState.from(payload: spent.snapshot.widgetPayload)
        #expect(fromPayload == fromSnap)

        let categoryOnly = resolver.addRecord(
            spent.state,
            type: .expense,
            category: "饮品",
            note: "",
            amountCents: 1_200,
            now: today.addingTimeInterval(30)
        )
        let catState = YoyuBudgetActivityAttributes.ContentState.from(snapshot: categoryOnly.snapshot)
        #expect(catState.latestRecordTitle == "饮品")
        #expect(catState.latestRecordAmountCents == 1_200)
    }
    #endif
}
