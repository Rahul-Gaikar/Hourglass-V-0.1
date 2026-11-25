import ActivityKit
import Foundation

/// Shows, updates and ends the session's Live Activity. A protocol so tests can record calls.
@MainActor
protocol SessionActivityControlling: AnyObject {
    /// Shows `state`, or ends the activity when it's `nil`.
    func show(_ state: HourglassActivityAttributes.ContentState?)
}

/// Live Activities through ActivityKit. If the user has turned them off, this quietly does nothing.
@MainActor
final class SessionActivityController: SessionActivityControlling {
    // `Activity` isn't `Sendable`, so only its id is kept here. The async ActivityKit calls run in
    // detached tasks that look the activity up themselves, so it never crosses actors.
    private var activityID: String?

    init() {
        // A relaunch after the app was killed starts with an idle timer, so any activity left over
        // from the previous run is out of date.
        Task.detached {
            for activity in Activity<HourglassActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    func show(_ state: HourglassActivityAttributes.ContentState?) {
        guard let state else {
            end()
            return
        }
        // Stale once the phase is due to end, so the Lock Screen can say it's complete
        // even if the app isn't running to update it.
        let content = ActivityContent(state: state, staleDate: state.isPaused ? nil : state.endDate)
        if let activityID {
            Task.detached { await Self.activity(withID: activityID)?.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // A failure (e.g. too many activities) just means no Lock Screen countdown this session.
        activityID = (try? Activity.request(attributes: HourglassActivityAttributes(), content: content))?.id
    }

    private func end() {
        guard let activityID else { return }
        self.activityID = nil
        Task.detached { await Self.activity(withID: activityID)?.end(nil, dismissalPolicy: .immediate) }
    }

    private nonisolated static func activity(withID id: String) -> Activity<HourglassActivityAttributes>? {
        Activity<HourglassActivityAttributes>.activities.first { $0.id == id }
    }
}
