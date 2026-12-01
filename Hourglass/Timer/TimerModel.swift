import Foundation
import Observation

/// Owns the running pomodoro and the user's durations, and makes sure a phase advances when its time is up.
@MainActor
@Observable
final class TimerModel {
    private static let settingsKey = "pomodoroSettings"
    private static let sessionKey = "currentSession"

    /// What's saved after every change so a session survives the app being killed.
    private struct SavedSession: Codable {
        var timer: PomodoroTimer
        var isTurnedOver: Bool
        /// Missing in sessions saved before plans existed, which decode as having none.
        var plan: SessionPlan?
    }

    private(set) var timer: PomodoroTimer
    /// The durations the user has chosen. They reach the timer only while it's idle, so editing them
    /// mid-session never makes the liquid jump; otherwise they apply from the next session.
    private(set) var settings: PomodoroSettings
    /// Whether the hourglass is currently drawn upside down, because the phone was turned over to start.
    private(set) var isTurnedOver = false
    /// The block of focus time being worked through, if one was planned. Kept once complete so the
    /// screen can say so, until a new plan is picked or the next session starts.
    private(set) var plan: SessionPlan?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let notifier: any SessionNotifying
    @ObservationIgnored private let liveActivity: any SessionActivityControlling
    @ObservationIgnored private let history: (any SessionRecording)?
    @ObservationIgnored private var completionTask: Task<Void, Never>?

    /// `notifier` and `liveActivity` default to the real system services; tests pass fakes.
    /// Completed sessions are recorded in `history` when one is given (previews run without).
    init(
        defaults: UserDefaults = .standard,
        notifier: (any SessionNotifying)? = nil,
        liveActivity: (any SessionActivityControlling)? = nil,
        history: (any SessionRecording)? = nil
    ) {
        self.defaults = defaults
        self.history = history
        self.notifier = notifier ?? SessionNotifier()
        self.liveActivity = liveActivity ?? SessionActivityController()
        let settings = Self.loadSettings(from: defaults)
        self.settings = settings
        if let saved = Self.loadSession(from: defaults) {
            // Picks up where the last launch left off. A phase that ended meanwhile is completed
            // (and recorded) by the first `refresh()`.
            var timer = saved.timer
            if timer.state == .idle {
                // Between sessions the user's current durations always apply.
                timer.settings = settings
            }
            self.timer = timer
            self.isTurnedOver = saved.isTurnedOver
            self.plan = saved.plan
            if self.plan?.isComplete == false {
                self.plan?.refit(to: settings)
            }
        } else {
            self.timer = PomodoroTimer(settings: settings)
        }
    }

    /// Asks for permission to ring when a session ends; the welcome card calls it before the first flip.
    func requestAlertPermission() async {
        await notifier.requestPermission()
    }

    /// Whether changed settings will wait for the current session to end.
    var settingsApplyNextSession: Bool {
        timer.state != .idle
    }

    func updateSettings(_ newSettings: PomodoroSettings) {
        guard newSettings != settings else { return }
        settings = newSettings
        saveSettings()
        if plan?.isComplete == false {
            plan?.refit(to: newSettings)
        }
        applySettingsIfIdle()
        saveSession()
    }

    /// Chooses the phase the next session starts in. Ignored unless idle.
    func selectPhase(_ phase: SessionPhase, at now: Date = .now) {
        guard timer.state == .idle, timer.phase != phase else { return }
        timer.select(phase)
        syncOutsideViews(at: now)
    }

    /// Plans `minutes` of focus and breaks, starting a fresh round with focus. Each session is still
    /// started by the user. Ignored unless idle.
    func startPlan(minutes: Int, at now: Date = .now) {
        guard timer.state == .idle else { return }
        timer.startNewRound()
        plan = SessionPlan(targetMinutes: minutes, settings: settings)
        syncOutsideViews(at: now)
    }

    /// Goes back to sessions without an end in sight.
    func endPlan(at now: Date = .now) {
        guard plan != nil else { return }
        plan = nil
        syncOutsideViews(at: now)
    }

    /// Starts or resumes when stopped, pauses when running.
    func toggle(at now: Date = .now) {
        if timer.isRunning {
            timer.pause(at: now)
        } else {
            startTimer(at: now)
        }
        scheduleCompletion(from: now)
        syncOutsideViews(at: now)
    }

    /// Freezes a running session. Does nothing otherwise.
    func pause(at now: Date = .now) {
        guard timer.isRunning else { return }
        toggle(at: now)
    }

    /// Continues a paused session. Does nothing otherwise.
    func resume(at now: Date = .now) {
        guard case .paused = timer.state else { return }
        toggle(at: now)
    }

    /// Starts the current session again from a full top bulb, using the latest durations.
    func restart(at now: Date = .now) {
        guard timer.state != .idle else { return }
        timer.reset()
        applySettingsIfIdle()
        timer.start(at: now)
        scheduleCompletion(from: now)
        syncOutsideViews(at: now)
    }

    /// Ends the current session early, without recording it, and readies the next one.
    func skip(at now: Date = .now) {
        guard timer.state != .idle else { return }
        timer.skip()
        completionTask?.cancel()
        applySettingsIfIdle()
        syncOutsideViews(at: now)
    }

    /// Turning the phone over starts the next session, like turning over a real hourglass.
    /// The drained bottom bulb becomes the full top one. Ignored unless idle, so a fumble can't
    /// restart a session in progress.
    func flip(at now: Date = .now) {
        guard timer.state == .idle else { return }
        isTurnedOver.toggle()
        startTimer(at: now)
        scheduleCompletion(from: now)
        syncOutsideViews(at: now)
    }

    func reset(at now: Date = .now) {
        timer.reset()
        completionTask?.cancel()
        applySettingsIfIdle()
        syncOutsideViews(at: now)
    }

    /// Advances the phase if it has ended. Call when the app returns to the foreground.
    func refresh(at now: Date = .now) {
        if let completed = timer.completeIfFinished(at: now) {
            history?.record(completed)
            if completed.phase == .focus {
                plan?.recordFocus()
            }
        }
        applySettingsIfIdle()
        scheduleCompletion(from: now)
        syncOutsideViews(at: now)
    }

    /// Starting a session after a finished plan goes back to sessions without a plan.
    private func startTimer(at now: Date) {
        if timer.state == .idle, plan?.isComplete == true {
            plan = nil
        }
        timer.start(at: now)
    }

    /// Keeps everything shown outside the app in step with the timer: the Live Activity while a
    /// session is running or paused, and the "session ended" alert while it's running.
    /// When a session ends with the app open, the alert is cancelled so it doesn't pop up over the hourglass.
    private func syncOutsideViews(at now: Date) {
        saveSession()
        liveActivity.show(HourglassActivityAttributes.ContentState(timer: timer, now: now))
        guard case .running(let endDate) = timer.state else {
            notifier.cancelSessionEnd()
            return
        }
        // The next phase's length comes from `settings`, which is what the timer will use by then.
        let alert = SessionAlert(finishing: timer.phase, next: timer.nextPhase, settings: settings)
        notifier.scheduleSessionEnd(at: endDate, alert: alert)
    }

    private func applySettingsIfIdle() {
        guard timer.state == .idle, timer.settings != settings else { return }
        timer.settings = settings
    }

    private func scheduleCompletion(from now: Date) {
        completionTask?.cancel()
        guard timer.isRunning else { return }
        let delay = timer.remaining(at: now)
        completionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    // MARK: - Persistence

    /// Saved settings, or the defaults when nothing is saved or the data can't be read.
    private static func loadSettings(from defaults: UserDefaults) -> PomodoroSettings {
        guard let data = defaults.data(forKey: settingsKey),
            let settings = try? JSONDecoder().decode(PomodoroSettings.self, from: data)
        else { return PomodoroSettings() }
        return settings
    }

    /// The session saved by the last launch, or `nil` when there's none or it can't be read.
    private static func loadSession(from defaults: UserDefaults) -> SavedSession? {
        guard let data = defaults.data(forKey: sessionKey) else { return nil }
        return try? JSONDecoder().decode(SavedSession.self, from: data)
    }

    private func saveSession() {
        let saved = SavedSession(timer: timer, isTurnedOver: isTurnedOver, plan: plan)
        // As with settings: if encoding ever failed, the previous save is kept.
        guard let data = try? JSONEncoder().encode(saved) else { return }
        defaults.set(data, forKey: Self.sessionKey)
    }

    private func saveSettings() {
        // Encoding a struct of plain integers can't realistically fail; if it ever did, the
        // change still applies for this launch and the previous saved value is kept.
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.settingsKey)
    }
}
