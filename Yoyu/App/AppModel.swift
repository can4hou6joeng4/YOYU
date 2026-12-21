import Foundation
import Observation
import WidgetKit
import YoyuCore

public struct ToastBanner: Equatable, Sendable {
    public let id: UUID
    public let message: String
    public let systemImage: String?
    public let undoRecordID: UUID?

    public init(
        id: UUID = UUID(),
        message: String,
        systemImage: String? = nil,
        undoRecordID: UUID? = nil
    ) {
        self.id = id
        self.message = message
        self.systemImage = systemImage
        self.undoRecordID = undoRecordID
    }
}

@MainActor
@Observable
public final class AppModel {
    public private(set) var state: YoyuState
    public private(set) var snapshot: YoyuSnapshot
    public private(set) var isLoaded = false

    public var privacyBlur = false
    public private(set) var isLiveActivityActive = false
    public var isAICoverEnabled: Bool {
        didSet {
            AICoverSettingsStore.setEnabled(isAICoverEnabled)
        }
    }
    public private(set) var generatingPlanIDs: Set<UUID> = []
    public private(set) var generatingItemIDs: Set<UUID> = []
    private var attemptedAICoverIDs: Set<UUID> = []
    public private(set) var toastBanner: ToastBanner?
    public var toastMessage: String? { toastBanner?.message }

    public var isQuickEntryPresented = false
    public var isChecklistPresented = false
    public var isBalanceSettingsPresented = false
    public var isTrendSheetPresented = false
    public var editingRecord: TransactionRecord?
    public var tagEditingRecord: TransactionRecord?
    public var isCreatePlanPresented = false
    public var editingPlan: WishPlan?
    public var deductingPlan: WishPlan?
    public var overduePlan: WishPlan?
    public var celebratingItem: OwnedItem?
    public var editingItemTarget: ItemEditTarget?

    public struct ItemEditTarget: Identifiable {
        public let id = UUID()
        public let item: OwnedItem?
    }

    private let repository: any YoyuRepository
    private let resolver: BudgetResolver
    private var toastDismissTask: Task<Void, Never>?
    private var pendingDeepLink: URL?

    public init(repository: any YoyuRepository, resolver: BudgetResolver = BudgetResolver()) {
        self.repository = repository
        self.resolver = resolver
        self.isAICoverEnabled = AICoverSettingsStore.isEnabled()
        let empty = YoyuSeedData.makeEmpty()
        let initial = resolver.resolve(empty)
        self.state = initial.state
        self.snapshot = initial.snapshot
    }

    public func bootstrap() async {
        do {
            if ProcessInfo.processInfo.arguments.contains("--uitest-reset") {
                LocalThumbnailStore.clearAll()
                WidgetQuickEntryStore.clearAll()
                UserDefaults.standard.removeObject(forKey: "yoyu.checklistLayoutMode")
                AICoverSettingsStore.reset()
                // UI 验证只使用本地占位封面，避免读取预设后触发真实生图请求。
                isAICoverEnabled = false
                generatingPlanIDs.removeAll()
                generatingItemIDs.removeAll()
                attemptedAICoverIDs.removeAll()
                let reset = try await repository.resetToEmpty(now: Date())
                state = reset.state
                snapshot = reset.snapshot
                await BudgetLiveActivityManager.stopAll()
                isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
                isLoaded = true
                return
            }
            let quick = WidgetQuickEntryStore.loadState()
            let loaded = try await repository.loadState(pendingWidgetEntries: quick.pendingEntries, now: Date())
            state = loaded.resolution.state
            snapshot = loaded.resolution.snapshot
            if !loaded.importedIDs.isEmpty {
                WidgetQuickEntryStore.markConsumed(ids: loaded.importedIDs)
                showToast("已同步桌面记账 \(loaded.importedIDs.count) 笔")
            }
            WidgetCenter.shared.reloadAllTimelines()
            await syncLiveActivity()
            isLoaded = true
            if !state.isConfigured {
                pendingDeepLink = nil
            }
        } catch {
            isLoaded = true
            if !state.isConfigured {
                pendingDeepLink = nil
            }
        }
    }

    public func refresh() async {
        let quick = WidgetQuickEntryStore.loadState()
        if let loaded = try? await repository.loadState(pendingWidgetEntries: quick.pendingEntries, now: Date()) {
            state = loaded.resolution.state
            snapshot = loaded.resolution.snapshot
            if !loaded.importedIDs.isEmpty {
                WidgetQuickEntryStore.markConsumed(ids: loaded.importedIDs)
                showToast("已同步桌面记账 \(loaded.importedIDs.count) 笔")
                WidgetCenter.shared.reloadAllTimelines()
            }
        } else {
            let resolved = resolver.resolve(state, now: Date())
            state = resolved.state
            snapshot = resolved.snapshot
            WidgetSnapshotStore.write(resolved.snapshot.widgetPayload)
            await reconcileWidgetQueueIfNeeded()
        }
        await syncLiveActivity()
    }

    public func completeSetup(initialBalanceCents: Int, startDate: Date, payday: Date) async {
        let resolved = resolver.completeSetup(
            state,
            initialBalanceCents: initialBalanceCents,
            startDate: startDate,
            payday: payday,
            now: Date()
        )
        await persist(resolved, toast: nil)
    }

    public func resetAllData() async {
        LocalThumbnailStore.clearAll()
        WidgetQuickEntryStore.clearAll()
        generatingPlanIDs.removeAll()
        generatingItemIDs.removeAll()
        attemptedAICoverIDs.removeAll()
        do {
            let reset = try await repository.resetToEmpty(now: Date())
            state = reset.state
            snapshot = reset.snapshot
            WidgetCenter.shared.reloadAllTimelines()
            await BudgetLiveActivityManager.stopAll()
            isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
        } catch {
            let empty = resolver.resolve(YoyuSeedData.makeEmpty(), now: Date())
            state = empty.state
            snapshot = empty.snapshot
            WidgetSnapshotStore.write(empty.snapshot.widgetPayload)
            WidgetCenter.shared.reloadAllTimelines()
            await BudgetLiveActivityManager.stopAll()
            isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
        }
    }

    private func reconcileWidgetQueueIfNeeded() async {
        let quick = WidgetQuickEntryStore.loadState()
        guard !quick.pendingEntries.isEmpty else { return }
        let beforeCount = state.records.count
        let result = resolver.reconcileWidgetEntries(
            state,
            pendingEntries: quick.pendingEntries,
            now: Date()
        )
        WidgetQuickEntryStore.markConsumed(ids: result.importedIDs)
        let added = max(0, result.resolution.state.records.count - beforeCount)
        if added > 0 || result.resolution.state != state {
            await persist(result.resolution, toast: added > 0 ? "已同步桌面记账 \(added) 笔" : nil)
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "yoyu" else { return }
        guard isLoaded else {
            pendingDeepLink = url
            return
        }
        switch url.host?.lowercased() {
        case "quick-entry":
            guard state.isConfigured, snapshot.displayState != .pending else { return }
            isChecklistPresented = false
            isBalanceSettingsPresented = false
            isTrendSheetPresented = false
            editingRecord = nil
            tagEditingRecord = nil
            isCreatePlanPresented = false
            editingPlan = nil
            deductingPlan = nil
            overduePlan = nil
            celebratingItem = nil
            editingItemTarget = nil
            isQuickEntryPresented = true
        case "today":
            isQuickEntryPresented = false
            isTrendSheetPresented = false
        default:
            break
        }
    }

    public func consumePendingDeepLinkIfNeeded() {
        guard isLoaded, let url = pendingDeepLink else { return }
        pendingDeepLink = nil
        handleDeepLink(url)
    }

    // MARK: - Transactions

    public func addRecord(
        type: EntryType,
        category: String,
        note: String,
        amountCents: Int,
        affectsToday: Bool
    ) async {
        let existingIDs = Set(state.records.map(\.id))
        let resolved = resolver.addRecord(
            state,
            type: type,
            category: category,
            note: note,
            amountCents: amountCents,
            affectsToday: affectsToday,
            now: Date()
        )
        let newRecordID = resolved.state.records.first(where: { !existingIDs.contains($0.id) })?.id
        let summary: String
        if resolved.snapshot.displayState == .pending {
            summary = "已记一笔"
        } else if resolved.snapshot.todayAvailableCents < 0 {
            summary = "已记一笔 · 今日超支 \(MoneyFormatter.currency(cents: abs(resolved.snapshot.todayAvailableCents)))"
        } else {
            summary = "已记一笔 · 今日还可花 \(MoneyFormatter.currency(cents: resolved.snapshot.todayAvailableCents))"
        }
        await persist(resolved, toast: nil)
        showToast(
            ToastBanner(
                message: summary,
                systemImage: "checkmark.circle.fill",
                undoRecordID: newRecordID
            ),
            durationSeconds: 3.4
        )
    }

    public func refundRecord(_ recordId: UUID, refundCents: Int) async {
        let resolved = resolver.refundRecord(state, recordId: recordId, refundCents: refundCents, now: Date())
        await persist(resolved, toast: "已退回 \(MoneyFormatter.currency(cents: refundCents))")
    }

    public func deleteRecord(_ recordId: UUID) async {
        let resolved = resolver.deleteRecord(state, recordId: recordId, now: Date())
        await persist(resolved, toast: "已删除流水并重算可花")
    }

    public func updateRecordTag(_ recordId: UUID, category: String, note: String? = nil) async {
        let cleanTag = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = resolver.updateRecordTag(state, recordId: recordId, category: cleanTag, note: note, now: Date())
        let toast = cleanTag.isEmpty ? "已设为留白" : "已贴上「\(cleanTag)」"
        await persist(resolved, toast: toast)
    }

    public func deleteCustomTag(_ tag: String, type: EntryType) async {
        let resolved = resolver.deleteCustomTag(state, tag: tag, type: type, now: Date())
        await persist(resolved, toast: "已移出标签「\(tag)」")
    }

    // MARK: - 6-Step Wish Plans

    public func createPlan(
        title: String,
        targetCents: Int,
        plannedDailyCents: Int,
        deductionMode: PlanDeductionMode,
        thumbnailData: Data?
    ) async {
        let planId = UUID()
        let fileName = thumbnailData.flatMap { LocalThumbnailStore.saveImageData($0) }
        let resolved = resolver.createPlan(
            state,
            id: planId,
            title: title,
            targetCents: targetCents,
            plannedDailyCents: plannedDailyCents,
            deductionMode: deductionMode,
            coverTheme: CoverTheme.infer(from: title),
            thumbnailFileName: fileName,
            now: Date()
        )
        await persist(resolved, toast: nil)

        if isAICoverEnabled && fileName == nil {
            schedulePlanCoverGeneration(planId: planId, title: title)
        }
    }

    public func updatePlan(
        planId: UUID,
        title: String,
        targetCents: Int,
        plannedDailyCents: Int,
        deductionMode: PlanDeductionMode,
        existingThumbnailFileName: String?,
        newThumbnailData: Data?,
        removedThumbnail: Bool
    ) async {
        var finalFileName = existingThumbnailFileName
        if removedThumbnail {
            LocalThumbnailStore.delete(fileName: existingThumbnailFileName)
            finalFileName = nil
        }
        if let newThumbnailData {
            LocalThumbnailStore.delete(fileName: existingThumbnailFileName)
            finalFileName = LocalThumbnailStore.saveImageData(newThumbnailData)
        }

        let resolved = resolver.updatePlan(
            state,
            planId: planId,
            title: title,
            targetCents: targetCents,
            plannedDailyCents: plannedDailyCents,
            deductionMode: deductionMode,
            coverTheme: CoverTheme.infer(from: title),
            thumbnailFileName: finalFileName,
            now: Date()
        )
        await persist(resolved, toast: "已修订心愿")

        if isAICoverEnabled && finalFileName == nil {
            schedulePlanCoverGeneration(planId: planId, title: title)
        }
    }

    public func deductToPlan(
        _ planId: UUID,
        mode: PlanDeductionMode,
        fixedAmountCents: Int? = nil
    ) async {
        let result = resolver.deductFromTodayAvailable(
            state,
            planId: planId,
            mode: mode,
            fixedAmountCents: fixedAmountCents,
            now: Date()
        )
        guard result.deductedCents > 0 else {
            showToast("今日暂无可拨入的余钱")
            return
        }
        await persist(
            result.resolution,
            toast: "已拨入 \(MoneyFormatter.wholeOrCurrency(cents: result.deductedCents))"
        )
    }

    public func postponePlan(_ planId: UUID, additionalDays: Int) async {
        let resolved = resolver.postponePlan(state, planId: planId, additionalDays: additionalDays, now: Date())
        await persist(resolved, toast: nil)
    }

    public func completeBuyPlan(_ planId: UUID) async {
        let result = resolver.completeBuyPlan(state, planId: planId, now: Date())
        await persist(result.resolution, toast: nil)
        if let created = result.createdItem {
            celebratingItem = created
            if isAICoverEnabled && created.thumbnailFileName == nil {
                scheduleItemCoverGeneration(itemId: created.id, title: created.title)
            }
        }
    }

    public func deletePlan(_ planId: UUID) async {
        let existing = state.plans.first { $0.id == planId }
        if let thumb = existing?.thumbnailFileName {
            LocalThumbnailStore.delete(fileName: thumb)
        }
        generatingPlanIDs.remove(planId)
        let resolved = resolver.deletePlan(state, planId: planId, now: Date())
        let refund = existing?.savedCents ?? 0
        await persist(resolved, toast: "心愿已作罢，释回 \(MoneyFormatter.currency(cents: refund, decimals: 0))")
    }

    // MARK: - Owned Items (Plan A)

    public func saveOwnedItem(
        id: UUID?,
        title: String,
        priceCents: Int,
        purchaseDate: Date,
        existingThumbnailFileName: String?,
        newThumbnailData: Data?,
        removedThumbnail: Bool
    ) async {
        var finalFileName = existingThumbnailFileName
        if removedThumbnail {
            LocalThumbnailStore.delete(fileName: existingThumbnailFileName)
            finalFileName = nil
        }
        if let newThumbnailData {
            LocalThumbnailStore.delete(fileName: existingThumbnailFileName)
            finalFileName = LocalThumbnailStore.saveImageData(newThumbnailData)
        }

        let targetItemId = id ?? UUID()
        let resolved = resolver.saveOwnedItem(
            state,
            id: id,
            newItemId: targetItemId,
            title: title,
            priceCents: priceCents,
            purchaseDate: purchaseDate,
            coverTheme: CoverTheme.infer(from: title),
            thumbnailFileName: finalFileName,
            now: Date()
        )
        await persist(resolved, toast: nil)

        if isAICoverEnabled && finalFileName == nil {
            scheduleItemCoverGeneration(itemId: targetItemId, title: title)
        }
    }

    public func deleteOwnedItem(_ itemId: UUID) async {
        if let item = state.ownedItems.first(where: { $0.id == itemId }) {
            LocalThumbnailStore.delete(fileName: item.thumbnailFileName)
        }
        generatingItemIDs.remove(itemId)
        let resolved = resolver.deleteOwnedItem(state, itemId: itemId, now: Date())
        await persist(resolved, toast: nil)
    }

    // MARK: - Cycle Calibration

    public func calibrateBalance(balanceCents: Int) async {
        let resolved = resolver.calibrateBalance(
            state,
            balanceCents: balanceCents,
            now: Date()
        )
        await persist(resolved, toast: nil)
    }

    public func updateCycleSettings(balanceCents: Int, daysUntilPayday: Int) async {
        let resolved = resolver.updateCycleSettings(
            state,
            balanceCents: balanceCents,
            daysUntilPayday: daysUntilPayday,
            now: Date()
        )
        await persist(resolved, toast: nil)
    }

    // MARK: - AI Cover Generation

    public func generateAICoverData(forTitle title: String) async throws -> Data {
        try await AICoverGenerator.generateCoverJPEG(title: title, isEnabled: isAICoverEnabled)
    }

    public func backfillMissingCoversIfNeeded() {
        guard isAICoverEnabled else { return }
        for plan in state.plans where plan.thumbnailFileName == nil && !attemptedAICoverIDs.contains(plan.id) {
            schedulePlanCoverGeneration(planId: plan.id, title: plan.title)
        }
        for item in state.ownedItems where item.thumbnailFileName == nil && !attemptedAICoverIDs.contains(item.id) {
            scheduleItemCoverGeneration(itemId: item.id, title: item.title)
        }
    }

    private func schedulePlanCoverGeneration(planId: UUID, title: String) {
        attemptedAICoverIDs.insert(planId)
        generatingPlanIDs.insert(planId)
        scheduleAICoverGeneration(title: title) { model, generatedFileName in
            model.resolver.attachPlanThumbnail(model.state, planId: planId, thumbnailFileName: generatedFileName, now: Date())
        } onFinish: { model in
            model.generatingPlanIDs.remove(planId)
        }
    }

    private func scheduleItemCoverGeneration(itemId: UUID, title: String) {
        attemptedAICoverIDs.insert(itemId)
        generatingItemIDs.insert(itemId)
        scheduleAICoverGeneration(title: title) { model, generatedFileName in
            model.resolver.attachOwnedItemThumbnail(model.state, itemId: itemId, thumbnailFileName: generatedFileName, now: Date())
        } onFinish: { model in
            model.generatingItemIDs.remove(itemId)
        }
    }

    private func scheduleAICoverGeneration(
        title: String,
        attach: @escaping @MainActor (AppModel, String) -> YoyuResolution?,
        onFinish: @escaping @MainActor (AppModel) -> Void
    ) {
        let enabledSnapshot = isAICoverEnabled
        Task { [weak self] in
            defer {
                if let self {
                    onFinish(self)
                }
            }
            guard let data = try? await AICoverGenerator.generateCoverJPEG(title: title, isEnabled: enabledSnapshot) else {
                return
            }
            guard let self, let fileName = LocalThumbnailStore.saveImageData(data) else {
                return
            }
            guard let updated = attach(self, fileName) else {
                LocalThumbnailStore.delete(fileName: fileName)
                return
            }
            await self.persist(updated, toast: "已为「\(title)」补全 AI 封面")
        }
    }

    // MARK: - Persistence

    private func persist(_ resolved: YoyuResolution, toast: String?) async {
        state = resolved.state
        snapshot = resolved.snapshot
        do {
            let saved = try await repository.save(resolved.state, now: Date())
            state = saved.state
            snapshot = saved.snapshot
        } catch {
            WidgetSnapshotStore.write(resolved.snapshot.widgetPayload)
        }
        WidgetCenter.shared.reloadAllTimelines()
        await syncLiveActivity()
        if let toast {
            showToast(toast)
        }
    }

    public func toggleLiveActivity() async {
        if BudgetLiveActivityManager.hasActiveActivity {
            await BudgetLiveActivityManager.stopAll()
            isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
            showToast("已关闭灵动岛实时余额")
            return
        }

        let result = await BudgetLiveActivityManager.start(snapshot: snapshot)
        isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
        switch result {
        case .started:
            showToast(ToastBanner(message: "已开启灵动岛 · 今日可花实时同步", systemImage: "checkmark.circle.fill"))
        case .stopped:
            showToast("已关闭灵动岛实时余额")
        case .unavailable:
            showToast("请在系统设置中开启实时活动权限")
        case .notReady:
            showToast("周期开始后可开启灵动岛")
        case .failed:
            showToast("未能开启灵动岛，请稍后重试")
        }
    }

    private func syncLiveActivity() async {
        await BudgetLiveActivityManager.sync(snapshot: snapshot)
        isLiveActivityActive = BudgetLiveActivityManager.hasActiveActivity
    }

    public func undoToastRecord() async {
        guard let recordID = toastBanner?.undoRecordID else { return }
        dismissToast()
        let resolved = resolver.deleteRecord(state, recordId: recordID, now: Date())
        await persist(resolved, toast: "已撤销刚才的记账")
    }

    public func dismissToast() {
        toastDismissTask?.cancel()
        toastBanner = nil
    }

    private func showToast(_ message: String, durationSeconds: Double = 2.4) {
        showToast(ToastBanner(message: message, systemImage: nil, undoRecordID: nil), durationSeconds: durationSeconds)
    }

    private func showToast(_ banner: ToastBanner, durationSeconds: Double = 2.4) {
        toastDismissTask?.cancel()
        toastBanner = banner
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(durationSeconds))
            guard !Task.isCancelled else { return }
            self?.toastBanner = nil
        }
    }
}
