import Foundation
import WanzaiCore
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// Manages iOS Dynamic Island & Lock Screen Live Activities for the active/upcoming class.
@MainActor
final class LiveActivityService {
    var isRunning: Bool {
        #if canImport(ActivityKit) && os(iOS)
        return !Activity<ClassActivityAttributes>.activities.isEmpty
        #else
        return false
        #endif
    }

    @discardableResult
    func start(
        courseID: Int,
        termLabel: String,
        courseName: String,
        room: String,
        timeLabel: String,
        sectionLabel: String,
        statusText: String = "即将上课",
        progress: Double = 0.2
    ) -> Bool {
        #if canImport(ActivityKit) && os(iOS)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
        let attributes = ClassActivityAttributes(courseID: courseID, termLabel: termLabel)
        let state = ClassActivityAttributes.ContentState(
            courseName: courseName,
            room: room,
            timeLabel: timeLabel,
            sectionLabel: sectionLabel,
            statusText: statusText,
            progress: min(max(progress, 0), 1)
        )
        do {
            _ = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil
            )
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    func endAll() async {
        #if canImport(ActivityKit) && os(iOS)
        for activity in Activity<ClassActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }
}
