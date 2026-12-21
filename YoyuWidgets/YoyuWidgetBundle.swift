import SwiftUI
import WidgetKit

@main
struct YoyuWidgetBundle: WidgetBundle {
    var body: some Widget {
        YoyuTodayWidget()
        #if canImport(ActivityKit)
        YoyuBudgetLiveActivity()
        #endif
    }
}
