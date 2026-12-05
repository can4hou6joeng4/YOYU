import AppIntents
import WidgetKit
import YoyuCore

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

    init() {}

    func perform() async throws -> some IntentResult {
        _ = WidgetQuickEntryStore.commitDraft()
        WidgetCenter.shared.reloadTimelines(ofKind: "YoyuTodayWidget")
        return .result()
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
