import Foundation
import SwiftData

public protocol YoyuRepository: Sendable {
    func loadState(now: Date) async throws -> YoyuResolution
    func loadState(pendingWidgetEntries: [PendingWidgetEntry], now: Date) async throws -> (resolution: YoyuResolution, importedIDs: [UUID])
    func save(_ state: YoyuState, now: Date) async throws -> YoyuResolution
    func exportJSON(now: Date) async throws -> Data
    func resetToEmpty(now: Date) async throws -> YoyuResolution
}

public actor SwiftDataYoyuRepository: YoyuRepository {
    private static let sharedDefault: SwiftDataYoyuRepository? = {
        guard let container = try? YoyuSchema.makeContainer() else { return nil }
        return SwiftDataYoyuRepository(container: container)
    }()

    public static func makeDefault() throws -> SwiftDataYoyuRepository {
        if let sharedDefault {
            return sharedDefault
        }
        let container = try YoyuSchema.makeContainer()
        return SwiftDataYoyuRepository(container: container)
    }

    private let container: ModelContainer
    private let resolver: BudgetResolver
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(container: ModelContainer, resolver: BudgetResolver = BudgetResolver()) {
        self.container = container
        self.resolver = resolver

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func loadState(now: Date = Date()) async throws -> YoyuResolution {
        try await loadState(pendingWidgetEntries: [], now: now).resolution
    }

    public func loadState(
        pendingWidgetEntries: [PendingWidgetEntry],
        now: Date = Date()
    ) async throws -> (resolution: YoyuResolution, importedIDs: [UUID]) {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<StoredYoyuState>(
            predicate: #Predicate { $0.singletonKey == "default" }
        )

        if let existing = try context.fetch(descriptor).first,
           let decoded = try? decoder.decode(YoyuState.self, from: existing.payloadData) {
            let resolved: YoyuResolution
            let importedIDs: [UUID]
            if !pendingWidgetEntries.isEmpty {
                let reconciled = resolver.reconcileWidgetEntries(
                    decoded,
                    pendingEntries: pendingWidgetEntries,
                    now: now
                )
                resolved = reconciled.resolution
                importedIDs = reconciled.importedIDs
            } else {
                resolved = resolver.resolve(decoded, now: now)
                importedIDs = []
            }

            if resolved.state != decoded {
                existing.payloadData = try encoder.encode(resolved.state)
                existing.updatedAt = now
                try context.save()
            }
            WidgetSnapshotStore.write(resolved.snapshot.widgetPayload, state: resolved.state)
            return (resolved, importedIDs)
        }

        let empty = YoyuSeedData.makeEmpty(now: now, calendar: resolver.calendar)
        let resolved = resolver.resolve(empty, now: now)
        WidgetSnapshotStore.write(resolved.snapshot.widgetPayload, state: resolved.state)
        return (resolved, [])
    }

    public func save(_ state: YoyuState, now: Date = Date()) async throws -> YoyuResolution {
        let resolved = resolver.resolve(state, now: now)
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<StoredYoyuState>(
            predicate: #Predicate { $0.singletonKey == "default" }
        )
        let data = try encoder.encode(resolved.state)
        if let existing = try context.fetch(descriptor).first {
            existing.payloadData = data
            existing.updatedAt = now
        } else {
            context.insert(StoredYoyuState(singletonKey: "default", payloadData: data, updatedAt: now))
        }
        try context.save()
        WidgetSnapshotStore.write(resolved.snapshot.widgetPayload, state: resolved.state)
        return resolved
    }

    public func exportJSON(now: Date = Date()) async throws -> Data {
        let resolution = try await loadState(now: now)
        return try encoder.encode(resolution.state)
    }

    public func resetToEmpty(now: Date = Date()) async throws -> YoyuResolution {
        let empty = YoyuSeedData.makeEmpty(now: now, calendar: resolver.calendar)
        return try await save(empty, now: now)
    }
}

public enum YoyuSeedData {
    public static func makeEmpty(
        now: Date = Date(),
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> YoyuState {
        let today = calendar.startOfDay(now)
        let payday = calendar.date(byAddingDays: 30, to: today)
        let paydayMonth = calendar.calendar.component(.month, from: payday)

        let cycle = BudgetCycleState(
            cycleName: "\(paydayMonth)月周期",
            currentBalanceCents: 0,
            cycleStartDate: today,
            paydayDate: payday,
            paydayAnchorDay: calendar.anchorDay(for: payday),
            dailyAnchorDate: today,
            dailyBudgetAnchorCents: 0,
            todaySpentCents: 0,
            updatedAt: now
        )

        return YoyuState(
            isConfigured: false,
            cycle: cycle,
            records: [],
            plans: [],
            ownedItems: []
        )
    }
    public static func makeDefault(
        now: Date = Date(),
        calendar: BudgetCalendar = BudgetCalendar()
    ) -> YoyuState {
        let today = calendar.startOfDay(now)
        let cycleStart = calendar.date(byAddingDays: -16, to: today)
        let payday = calendar.date(byAddingDays: 14, to: today)
        let paydayMonth = calendar.calendar.component(.month, from: payday)

        let cycle = BudgetCycleState(
            cycleName: "\(paydayMonth)月周期",
            currentBalanceCents: 410_544, // ¥4,105.44
            cycleStartDate: cycleStart,
            paydayDate: payday,
            paydayAnchorDay: calendar.anchorDay(for: payday),
            dailyAnchorDate: today,
            dailyBudgetAnchorCents: 29_900, // 日均 ¥299.00
            todaySpentCents: 8_150, // 今日已花 ¥81.50
            updatedAt: now
        )

        let plans: [WishPlan] = [
            WishPlan(
                title: "滑雪课程与雪板",
                targetCents: 350_000,
                savedCents: 280_000,
                plannedDays: 14,
                createdAt: calendar.date(byAddingDays: -21, to: today),
                targetDate: payday,
                dailyReserveCents: 5_000,
                coverTheme: .mountain
            ),
            WishPlan(
                title: "降噪头戴耳机",
                targetCents: 180_000,
                savedCents: 80_000,
                plannedDays: 20,
                createdAt: calendar.date(byAddingDays: -10, to: today),
                targetDate: calendar.date(byAddingDays: 20, to: today),
                dailyReserveCents: 5_000,
                coverTheme: .headphones
            ),
        ]

        let ownedItems: [OwnedItem] = [
            OwnedItem(
                title: "Babolat 网球拍",
                priceCents: 127_900,
                purchaseDate: calendar.date(byAddingDays: -152, to: today),
                coverTheme: .racket
            ),
            OwnedItem(
                title: "富士 X100VI 相机",
                priceCents: 1_139_000,
                purchaseDate: calendar.date(byAddingDays: -261, to: today),
                coverTheme: .camera
            ),
        ]

        let records: [TransactionRecord] = [
            TransactionRecord(
                type: .expense,
                category: "餐饮",
                note: "麦当劳双人餐",
                amountCents: 5_260,
                createdAt: now.addingTimeInterval(-3600)
            ),
            TransactionRecord(
                type: .expense,
                category: "饮品",
                note: "生椰拿铁",
                amountCents: 2_890,
                createdAt: now.addingTimeInterval(-14_400)
            ),
            TransactionRecord(
                type: .expense,
                category: "运动",
                note: "网球双打场地费",
                amountCents: 24_000,
                createdAt: calendar.date(byAddingDays: -1, to: today).addingTimeInterval(19 * 3600)
            ),
            TransactionRecord(
                type: .expense,
                category: "购物",
                note: "冬日徒步冲锋衣",
                amountCents: 41_956,
                createdAt: calendar.date(byAddingDays: -2, to: today).addingTimeInterval(22 * 3600)
            ),
            TransactionRecord(
                type: .expense,
                category: "出行",
                note: "机场快线与地铁",
                amountCents: 4_800,
                createdAt: calendar.date(byAddingDays: -5, to: today).addingTimeInterval(9 * 3600)
            ),
        ]

        return YoyuState(cycle: cycle, records: records, plans: plans, ownedItems: ownedItems)
    }
}
