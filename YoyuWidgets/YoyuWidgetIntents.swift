import AppIntents
import WidgetKit
import YoyuCore
#if canImport(ActivityKit)
import ActivityKit
#endif

struct YoyuWidgetKeypadIntent: AppIntent {
    static let title: LocalizedStringResource = "小组件数字键"
    static let isDiscoverable: Bool = false

    @Parameter(title: "按键")
    var key: String

    init() {
        self.key = ""
    }

    init(key: String) {
        self.key = key
    }

    func perform() async throws -> some IntentResult {
        WidgetQuickEntryStore.applyKey(key)
        WidgetCenter.shared.reloadTimelines(ofKind: "YoyuTodayWidget")
        return .result()
    }
}

struct YoyuSubmitWidgetEntryIntent: AppIntent {
    static let title: LocalizedStringResource = "小组件确认记一笔"
    static let isDiscoverable: Bool = false

    @Parameter(title: "分类", default: "")
    var category: String

    init() {
        self.category = ""
    }

    init(category: String) {
        self.category = category
    }

    func perform() async throws -> some IntentResult {
        _ = WidgetQuickEntryStore.commitDraft(category: category)
        WidgetCenter.shared.reloadTimelines(ofKind: "YoyuTodayWidget")
        await syncLiveActivitiesFromWidget()
        return .result()
    }

    private func syncLiveActivitiesFromWidget() async {
        #if canImport(ActivityKit)
        let activities = Activity<YoyuBudgetActivityAttributes>.activities
        guard !activities.isEmpty else { return }
        let effective = WidgetQuickEntryStore.effectiveSnapshot()
        guard effective.payload.isConfigured else { return }
        let state = YoyuBudgetActivityAttributes.ContentState.from(payload: effective.payload)
        let staleDate = Calendar.current.date(byAdding: .hour, value: 8, to: Date()) ?? Date().addingTimeInterval(28_800)
        let content = ActivityContent(state: state, staleDate: staleDate)
        for activity in activities {
            await activity.update(content)
        }
        #endif
    }
}

struct YoyuClearWidgetDraftIntent: AppIntent {
    static let title: LocalizedStringResource = "清空小组件输入草稿"
    static let isDiscoverable: Bool = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetQuickEntryStore.clearDraft()
        WidgetCenter.shared.reloadTimelines(ofKind: "YoyuTodayWidget")
        return .result()
    }
}
