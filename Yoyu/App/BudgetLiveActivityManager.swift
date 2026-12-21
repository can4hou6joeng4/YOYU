import Foundation
import YoyuCore

#if canImport(ActivityKit)
import ActivityKit
#endif

public enum LiveActivityToggleResult: Sendable, Equatable {
    case started
    case stopped
    case unavailable
    case notReady
    case failed
}

@MainActor
enum BudgetLiveActivityManager {
    static var hasActiveActivity: Bool {
        #if canImport(ActivityKit)
        return !Activity<YoyuBudgetActivityAttributes>.activities.isEmpty
        #else
        return false
        #endif
    }

    static func start(snapshot: YoyuSnapshot) async -> LiveActivityToggleResult {
        guard snapshot.isConfigured, snapshot.displayState != .pending else {
            return .notReady
        }
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return .unavailable
        }
        let state = YoyuBudgetActivityAttributes.ContentState.from(snapshot: snapshot)
        let content = ActivityContent(state: state, staleDate: nextStaleDate())

        let existing = Activity<YoyuBudgetActivityAttributes>.activities
        if let first = existing.first {
            await first.update(content)
            for extra in existing.dropFirst() {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
            return .started
        }

        let attributes = YoyuBudgetActivityAttributes(cycleName: snapshot.cycleName)
        do {
            _ = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return .started
        } catch {
            return .failed
        }
        #else
        return .unavailable
        #endif
    }

    static func sync(snapshot: YoyuSnapshot) async {
        #if canImport(ActivityKit)
        let activities = Activity<YoyuBudgetActivityAttributes>.activities
        guard !activities.isEmpty else { return }

        guard snapshot.isConfigured, snapshot.displayState != .pending else {
            await stopAll()
            return
        }

        let state = YoyuBudgetActivityAttributes.ContentState.from(snapshot: snapshot)
        let content = ActivityContent(state: state, staleDate: nextStaleDate())
        for activity in activities {
            await activity.update(content)
        }
        #endif
    }

    static func stopAll() async {
        #if canImport(ActivityKit)
        for activity in Activity<YoyuBudgetActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }

    private static func nextStaleDate() -> Date {
        Calendar.current.date(byAdding: .hour, value: 8, to: Date()) ?? Date().addingTimeInterval(28_800)
    }
}
