import SwiftUI

/// The hourglass fills a plain black screen. While a session runs nothing else is shown: a tap shows
/// the time for a moment, pulling up anywhere brings up the session controls, and laying the
/// phone on its side pauses until it's stood upright again. Hold and spin the hourglass (or turn the
/// phone over) to start, and shake to reset. Between sessions, a tap or a pull up brings up the plan
/// card, swiping right-to-left opens the timer picker and left-to-right the mode picker. Both cards
/// open the history from their Today row. Every gesture works anywhere on the screen (`ScreenTouch`).
struct TimerScreen: View {
    /// How often to check for a flip or a shake. Well above human speed, far below the frame rate.
    private static let motionCheckInterval = Duration.milliseconds(50)
    /// How long a tap shows the time while running.
    private static let timeShownFor = Duration.seconds(4)

    @State private var model: TimerModel
    @State private var simulation = LiquidSimulation()
    @State private var motion = MotionProvider()
    @State private var flipDetector = FlipDetector()
    @State private var shakeDetector = ShakeDetector()
    @State private var sidewaysDetector = SidewaysDetector()
    /// The phone is lying on its side (landscape).
    @State private var isLyingDown = false
    /// Which edge is down while lying on its side, in the hourglass's frame.
    @State private var isRightEdgeDown = true
    /// The session was paused by laying the phone on its side, so standing it up resumes it.
    @State private var isPausedSideways = false
    /// A tap is showing the time over the running liquid.
    @State private var isShowingTime = false
    @State private var timeHideTask: Task<Void, Never>?
    /// The card pulled up from the bottom: the plan between sessions, the controls during one.
    @State private var isShowingSessionControls = false
    /// How far a pull up has dragged the card open (or a drag on the card has dragged it closed).
    @State private var controlsDrag: CGFloat = 0
    /// The finger on the screen, while there is one, and what it has turned out to be.
    @State private var touch: ScreenTouch?
    /// Where that finger is, in global coordinates.
    @State private var touchLocation = CGPoint.zero
    /// Times the hold: shows the ring, then makes the glass ready to spin.
    @State private var holdTask: Task<Void, Never>?
    /// The ring is drawing round a held finger.
    @State private var isShowingHoldRing = false
    /// When the finger that the lens is drawn for landed; the lens stays on screen (finishing its
    /// exit) until this is cleared.
    @State private var ringStart: Date?
    /// When that finger lifted, if it has.
    @State private var ringReleasedAt: Date?
    @State private var ringCleanup: Task<Void, Never>?
    /// 0...1: how far everything but the glass has faded while the hold builds (the screen going quiet).
    @State private var holdQuiet: Double = 0
    /// Where the ring layer sits on screen, so the ring can be centred on the finger exactly.
    @State private var ringLayerOrigin = CGPoint.zero
    /// Lets the screen tidy up if the system cancels a touch without ending it.
    @GestureState private var isTouching = false
    @State private var spin = HourglassSpin()
    /// The press-and-hold that starts a spin has been recognised.
    @State private var isHoldingSpin = false
    /// The held glass has been turned all the way over and is waiting for the finger to lift.
    @State private var isFullyTurned = false
    /// A completed spin is finishing its turn; the session starts when it lands.
    @State private var isTurningOver = false
    @State private var isShowingDurations = false
    @State private var isShowingHistory = false
    /// How far a finger has dragged the history sidebar closed (negative).
    @State private var historyDrag: CGFloat = 0
    @State private var isConfirmingReset = false
    @State private var screenFrame = CGRect.zero
    /// The sheet edits this copy; each change is handed to the model, which saves and applies it.
    @State private var draftSettings = PomodoroSettings()
    /// The idle picker that's open, if any.
    @State private var panel: IdlePanel?
    /// How far a finger has dragged a picker open or closed, in points.
    @State private var panelDrag: CGFloat = 0
    /// A horizontal swipe across the idle glass has been recognised.
    @State private var isSwipingPanel = false
    /// The timer wheel's position: an index into `PomodoroSettings.minuteRange`, fractional mid-drag.
    @State private var timerPosition: Double = 24
    /// The mode wheel's position: an index into `SessionPhase.pickerOrder`, fractional mid-drag.
    @State private var modePosition: Double = 1
    @State private var tuning = GlassTuning()
    /// Which gestures have been taught and tried; drives the welcome card and the one-time hints.
    @State private var onboarding = OnboardingProgress.load(from: .standard)
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `history` receives completed sessions; pass `nil` (e.g. in previews) to keep none.
    init(history: (any SessionRecording)? = nil) {
        _model = State(initialValue: TimerModel(history: history))
    }

    var body: some View {
        ZStack(alignment: .leading) {
            interactiveHourglass
            holdRingLayer
            sessionOverlay
            panelLayer
            historyLayer
            welcomeLayer
        }
        .background {
            Color.black
                .ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: {
                    screenFrame = $0
                }
        }
        .preferredColorScheme(.dark)
        // Fully immersive while the liquid runs.
        .statusBarHidden(model.timer.isRunning || isLyingDown)
        .persistentSystemOverlays(model.timer.isRunning || isLyingDown ? .hidden : .automatic)
        // A pull up from the very bottom edge opens the controls rather than leaving the app.
        .defersSystemGestures(on: model.timer.state == .idle ? [] : model.isTurnedOver ? .top : .bottom)
        .sheet(isPresented: $isShowingDurations) {
            DurationsSheet(
                settings: $draftSettings,
                appliesNextSession: model.settingsApplyNextSession,
                onResetOnboarding: resetOnboarding
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .alert("Reset session?", isPresented: $isConfirmingReset) {
            Button("Reset", role: .destructive) { model.reset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The current session's progress will be lost.")
        }
        .modifier(feedback)
        .onChange(of: draftSettings) { _, settings in
            model.updateSettings(settings)
        }
        .onChange(of: model.timer.isRunning) { _, isRunning in
            // However the session started (button, spin or flip), get out of the way of the liquid.
            if isRunning {
                isShowingDurations = false
                closePanel()
            }
        }
        .onChange(of: model.timer.state == .idle) { _, isIdle in
            // A session started, ended, was skipped or reset: the card that was up no longer applies.
            isShowingSessionControls = false
            if !isIdle {
                onboarding.recordSessionStart()
            }
            if isIdle {
                isPausedSideways = false
                hideTime()
            }
        }
        .onChange(of: isShowingSessionControls) { _, isShowing in
            guard isShowing else { return }
            onboarding.learn(model.timer.state == .idle ? .planCard : .sessionCard)
        }
        .onChange(of: panel) { _, panel in
            if panel != nil { onboarding.learn(.picker) }
        }
        .onChange(of: onboarding) { _, progress in
            progress.save(to: .standard)
        }
        .task { await watchMotion() }
        .onAppear {
            // Completes a session restored from a previous launch if it ended while the app was closed,
            // and re-schedules its alert and Live Activity otherwise. (`scenePhase` doesn't report the
            // initial `.active`, so the onChange below doesn't cover launch.)
            model.refresh()
            motion.start()
        }
        .onDisappear { motion.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refresh()
                motion.start()
            } else {
                motion.stop()
            }
        }
    }

    /// The hourglass with its gestures and accessibility; split out of `body` to keep type-checking fast.
    private var interactiveHourglass: some View {
        liveHourglass
            .contentShape(.rect)
            .gesture(screenGesture, isEnabled: onboarding.hasWelcomed && !isTurningOver)
            .onChange(of: isTouching) { _, isTouching in
                if !isTouching, touch != nil { touchCancelled() }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hourglass")
            .accessibilityValue(accessibilityStatus)
            .accessibilityHint("Double-tap for controls")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { setSessionControls(true) }
            .accessibilityAction(named: "History") { setHistory(true) }
            .accessibilityAction(named: "Change length") { openPanel(.timer) }
            .accessibilityAction(named: "Change mode") { openPanel(.mode) }
    }

    private var sessionOverlay: some View {
        SessionOverlay(
            model: model,
            isShowingTime: isShowingTime,
            isShowingControls: $isShowingSessionControls,
            headerOpacity: max(0, 1 - abs(panelReveal) * 2.5) * (1 - Self.quietDimming * quietness),
            isLyingDown: isLyingDown,
            resumesWhenUpright: isPausedSideways,
            isRightEdgeDown: isRightEdgeDown,
            onboarding: onboarding,
            allowsPlanCard: allowsPlanCard,
            onPickPlan: pickPlan,
            onDurations: {
                draftSettings = model.settings
                isShowingDurations = true
            },
            onStart: startOrResume,
            onHistory: {
                setSessionControls(false)
                setHistory(true)
            },
            controlsDrag: $controlsDrag
        )
    }

    /// Between sessions the plan card can be pulled up, except while a picker is out or the glass is
    /// held or turning.
    private var allowsPlanCard: Bool {
        onboarding.hasWelcomed && visiblePanel == nil && !isTurningOver && !isHoldingSpin
    }

    /// How much of the time and words fade while a hold builds.
    private static let quietDimming = 0.85

    /// The screen stays quiet from the hold until the turned glass lands and the session starts.
    private var quietness: Double {
        isTurningOver ? 1 : holdQuiet
    }

    /// A pull up would bring up a card: the session controls, or the plan between sessions. Not while
    /// the phone lies on its side, where the overlay shows only the paused labels.
    private var canPullUp: Bool {
        let isInSession = model.timer.state != .idle
        let showsSideways = isLyingDown && !model.timer.isRunning && isInSession
        return !showsSideways && (isInSession || allowsPlanCard)
    }

    private var feedback: Feedback {
        Feedback(
            isRunning: model.timer.isRunning,
            isShowingHoldRing: isShowingHoldRing,
            isHoldingSpin: isHoldingSpin,
            isFullyTurned: isFullyTurned,
            isShowingHistory: isShowingHistory,
            isConfirmingReset: isConfirmingReset,
            panel: panel
        )
    }

    /// Haptics for the screen's state changes.
    private struct Feedback: ViewModifier {
        let isRunning: Bool
        let isShowingHoldRing: Bool
        let isHoldingSpin: Bool
        let isFullyTurned: Bool
        let isShowingHistory: Bool
        let isConfirmingReset: Bool
        let panel: IdlePanel?

        func body(content: Content) -> some View {
            content
                .sensoryFeedback(trigger: isRunning) { _, isRunning -> SensoryFeedback? in
                    isRunning ? .start : .stop
                }
                // A soft tap as the ring starts round a held finger, a firmer one when it closes and
                // the glass is ready to spin.
                .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: isShowingHoldRing) { _, isShowing in
                    isShowing
                }
                .sensoryFeedback(.impact(weight: .medium), trigger: isHoldingSpin) { _, isHolding in isHolding }
                // A firmer click when the glass reaches the end of its turn: let go to start.
                .sensoryFeedback(.impact(weight: .medium), trigger: isFullyTurned) { _, isTurned in isTurned }
                .sensoryFeedback(.selection, trigger: isShowingHistory)
                .sensoryFeedback(.warning, trigger: isConfirmingReset) { _, isConfirming in isConfirming }
                .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: panel)
        }
    }

    // MARK: - Hourglass

    /// The liquid. Between sessions the glass slides aside and zooms in when a picker is swiped open.
    private var liveHourglass: some View {
        let timer = model.timer
        let reveal = panelReveal
        return TimelineView(.animation) { context in
            let now = context.date
            let look = tuning.advance(
                neckTarget: HourglassProfile.neckHalfWidth(forMinutes: shownMinutes),
                colourTarget: shownPalettePosition,
                readinessTarget: isReadyToSpin ? 1 : 0,
                at: now,
                reduceMotion: reduceMotion
            )
            let frame = simulation.advance(
                to: now,
                gravity: orientedGravity,
                reduceMotion: reduceMotion,
                isLyingDown: isLyingDown && !timer.isRunning,
                // Drawing in moves the glass away from the user; the liquid trails it.
                depth: look.readiness
            )
            HourglassView(
                progress: timer.liquidProgress(at: now),
                isFlowing: timer.isRunning,
                palette: .blended(atPickerPosition: look.palettePosition),
                frame: frame,
                isTurnedOver: model.isTurnedOver,
                spin: spin.angle(at: now),
                profile: HourglassProfile(neckHalfWidth: look.neckHalfWidth),
                inset: CGFloat(look.readiness) * Self.readyToSpinInset
            )
            .ignoresSafeArea()
        }
        .scaleEffect(1 + 0.4 * abs(reveal))
        .offset(x: CGFloat(reveal) * screenFrame.width * 0.32)
    }

    /// The ring round a finger held on the idle glass, in the colour of the session it will start.
    private var holdRingLayer: some View {
        TimelineView(.animation(paused: ringStart == nil)) { context in
            if let ringStart {
                let look = ScreenTouch.ring(
                    heldFor: context.date.timeIntervalSince(ringStart),
                    releasedAfter: ringReleasedAt?.timeIntervalSince(ringStart)
                )
                HoldRing(
                    progress: look.progress,
                    opacity: look.opacity,
                    scale: look.scale,
                    colour: LiquidPalette.forPhase(model.timer.phase).surface
                )
                .position(x: touchLocation.x - ringLayerOrigin.x, y: touchLocation.y - ringLayerOrigin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Measured rather than assumed: the touch is in global coordinates, and this layer needn't
        // start at the top of the screen.
        .onGeometryChange(for: CGPoint.self) {
            $0.frame(in: .global).origin
        } action: {
            ringLayerOrigin = $0
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var accessibilityStatus: String {
        let timer = model.timer
        let remaining = TimeLabel.text(for: timer.remaining(at: .now))
        switch timer.state {
        case .idle:
            return "\(timer.phase.title), \(remaining). Not started"
        case .running:
            return "\(timer.phase.title), running"
        case .paused:
            return "\(timer.phase.title), \(remaining) left, paused"
        }
    }

    // MARK: - Gestures

    /// How far the glass draws in from the screen edges once a hold is recognised, as a cue that it
    /// can now be spun. Drawn per frame, so it never animates the rotation along with it.
    private static let readyToSpinInset: CGFloat = 24

    /// Held and ready to spin, or finishing a turn: the glass stays drawn in until it lands.
    private var isReadyToSpin: Bool {
        isHoldingSpin || isTurningOver
    }

    /// Spinning only starts a session, so it's only offered between sessions (and after the welcome).
    private var canSpin: Bool {
        model.timer.state == .idle && !isTurningOver && panel == nil && onboarding.hasWelcomed
    }

    /// Running: show (or hide) the time. Otherwise: the card (the plan, or the session controls).
    private func handleTap() {
        // A hold that was released without turning isn't a tap.
        guard !isHoldingSpin, !isTurningOver, !isSwipingPanel, onboarding.hasWelcomed else { return }
        if model.timer.isRunning {
            isShowingTime ? hideTime() : showTimeBriefly()
        } else {
            setSessionControls(true)
        }
    }

    private func showTimeBriefly() {
        withAnimation(.easeInOut(duration: 0.3)) { isShowingTime = true }
        timeHideTask?.cancel()
        timeHideTask = Task {
            try? await Task.sleep(for: Self.timeShownFor)
            guard !Task.isCancelled else { return }
            hideTime()
        }
    }

    private func hideTime() {
        timeHideTask?.cancel()
        timeHideTask = nil
        withAnimation(.easeInOut(duration: 0.3)) { isShowingTime = false }
    }

    private func setSessionControls(_ isShowing: Bool) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.12)) {
            isShowingSessionControls = isShowing
            controlsDrag = 0
        }
    }

    /// Every touch on the screen: a hold readies the glass to spin, a sideways drag opens a picker,
    /// a drag up pulls up the card, and a quick lift is a tap, wherever on the screen they start.
    private var screenGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged(touchChanged)
            .onEnded(touchEnded)
    }

    /// Towards the top of what the user is reading, which is screen-down once the glass is turned over.
    private func upward(_ translation: CGSize) -> CGFloat {
        model.isTurnedOver ? translation.height : -translation.height
    }

    private func touchChanged(_ value: DragGesture.Value) {
        if touch == nil {
            // Timed by the clock the ring is drawn against, not the event's own timestamp, which
            // needn't share its reference.
            touch = ScreenTouch(start: .now)
            if canSpin {
                holdTask = Task { await timeHold() }
            }
        }
        touchLocation = value.location
        guard var current = touch else { return }
        let up = upward(value.translation)
        let kind = current.moved(across: value.translation.width, up: up, canSwipe: canSpin, canPullUp: canPullUp)
        touch = current

        switch kind {
        case .undecided:
            break
        case .hold:
            guard isHoldingSpin, !isTurningOver else { return }
            let centre = CGPoint(x: screenFrame.midX, y: screenFrame.midY)
            // Turned all the way over, the glass waits there until the finger lifts, then
            // starts in place rather than being turned again.
            isFullyTurned = spin.track(touch: value.location, around: centre)
        case .swipe:
            if !isSwipingPanel {
                cancelHold()
                isSwipingPanel = true
                syncWheels()
            }
            panelDrag = value.translation.width
        case .pullUp:
            cancelHold()
            controlsDrag = max(0, up)
        case .ignored:
            cancelHold()
        }
    }

    private func touchEnded(_ value: DragGesture.Value) {
        guard let ended = touch else { return }
        touch = nil
        cancelHold()
        switch ended.kind {
        case .undecided:
            if ended.isTap(endedAt: .now, canHold: canSpin) {
                handleTap()
            }
        case .hold:
            if isHoldingSpin {
                releaseSpin()
            }
        case .swipe:
            isSwipingPanel = false
            settlePanel(predictedTranslation: value.predictedEndTranslation.width)
        case .pullUp:
            let opens = ScreenTouch.pullUpOpens(
                up: upward(value.translation),
                predictedUp: upward(value.predictedEndTranslation)
            )
            setSessionControls(opens)
        case .ignored:
            break
        }
    }

    /// The system took the touch away (a call, Control Centre) without ending it: put things back.
    private func touchCancelled() {
        let cancelled = touch
        touch = nil
        cancelHold()
        switch cancelled?.kind {
        case .hold where isHoldingSpin:
            releaseSpin()
        case .swipe:
            isSwipingPanel = false
            settlePanel(predictedTranslation: panelDrag)
        case .pullUp:
            setSessionControls(false)
        default:
            break
        }
    }

    /// Lets the lens finish on its own: shrinking away if the hold hadn't completed, or growing out
    /// with the glass if it had. Then takes it off screen.
    private func releaseRing() {
        guard let start = ringStart, ringReleasedAt == nil else { return }
        let now = Date.now
        ringReleasedAt = now
        let lingers = ScreenTouch.ringLingers(releasedAfter: now.timeIntervalSince(start))
        ringCleanup = Task {
            try? await Task.sleep(for: .seconds(lingers))
            guard !Task.isCancelled, ringStart == start else { return }
            ringStart = nil
            ringReleasedAt = nil
        }
    }

    /// Shows the ring once the finger has stayed down a moment, then readies the glass to spin if it
    /// stays down (and still) for the whole hold.
    private func timeHold() async {
        try? await Task.sleep(for: .seconds(ScreenTouch.ringDelay))
        guard !Task.isCancelled, let current = touch, current.kind == .undecided else { return }
        isShowingHoldRing = true
        ringCleanup?.cancel()
        ringStart = current.start
        ringReleasedAt = nil
        // Everything but the glass fades as the ring closes.
        withAnimation(.easeIn(duration: ScreenTouch.holdDuration - ScreenTouch.ringDelay)) {
            holdQuiet = 1
        }
        try? await Task.sleep(for: .seconds(ScreenTouch.holdDuration - ScreenTouch.ringDelay))
        guard !Task.isCancelled, touch?.kind == .undecided, canSpin else { return }
        touch?.recogniseHold()
        isHoldingSpin = true
    }

    private func cancelHold() {
        holdTask?.cancel()
        holdTask = nil
        isShowingHoldRing = false
        releaseRing()
        if holdQuiet > 0 {
            withAnimation(.easeOut(duration: 0.3)) { holdQuiet = 0 }
        }
    }

    private func releaseSpin() {
        isHoldingSpin = false
        isFullyTurned = false
        guard let duration = spin.release(at: .now) else { return }
        finishTurn(after: duration)
    }

    /// Lets the glass land upside down, then starts the session. The glass is symmetrical, so
    /// swapping the half-turned, drained view for an upright, full one is seamless.
    private func finishTurn(after duration: TimeInterval) {
        isTurningOver = true
        Task {
            try? await Task.sleep(for: .seconds(duration))
            spin = HourglassSpin()
            isTurningOver = false
            if model.timer.state == .idle {
                model.toggle()
            }
        }
    }

    /// Picking the plan already under way keeps its progress; `nil` goes back to no plan.
    private func pickPlan(_ minutes: Int?) {
        guard let minutes else {
            model.endPlan()
            return
        }
        if let plan = model.plan, !plan.isComplete, plan.targetMinutes == minutes { return }
        model.startPlan(minutes: minutes)
    }

    private func startOrResume() {
        guard model.timer.state == .idle else {
            model.toggle()
            return
        }
        setSessionControls(false)
        if reduceMotion {
            model.toggle()
        } else {
            finishTurn(after: spin.turnOver(at: .now))
        }
    }

    // MARK: - Idle pickers

    /// Points a finger travels to open or close a picker completely.
    private var panelDistance: CGFloat {
        screenFrame.width * PanelSwipe.distanceShare
    }

    /// -1 timer fully open, 0 closed, 1 mode fully open; follows the finger mid-swipe.
    private var panelReveal: Double {
        PanelSwipe.reveal(from: panel, translation: panelDrag, distance: panelDistance)
    }

    /// The picker being shown, including while it's still being dragged open.
    private var visiblePanel: IdlePanel? {
        if let panel { return panel }
        let reveal = panelReveal
        return reveal < 0 ? .timer : reveal > 0 ? .mode : nil
    }

    /// The session length the neck is shaped for: the timer wheel while it's out (fractional, so the
    /// neck follows the finger), the mode being picked, or else the current phase.
    private var shownMinutes: Double {
        switch visiblePanel {
        case .timer:
            return (timerPosition + 1).clamped(to: 1...Double(PomodoroSettings.minuteRange.upperBound))
        case .mode:
            return Double(model.settings.minutes(for: pickedPhase))
        case nil:
            return model.timer.phaseDuration / 60
        }
    }

    /// The liquid colour, as a position in `SessionPhase.pickerOrder`; fractional mid-drag so colours blend.
    private var shownPalettePosition: Double {
        visiblePanel == .mode ? modePosition : Double(model.timer.phase.pickerIndex)
    }

    private var pickedPhase: SessionPhase {
        let order = SessionPhase.pickerOrder
        return order[Int(modePosition.rounded()).clamped(to: 0...(order.count - 1))]
    }

    private var modeRows: [WheelRow] {
        SessionPhase.pickerOrder.map { phase in
            WheelRow(title: phase.title, subtitle: "\(model.settings.minutes(for: phase)) min")
        }
    }

    @ViewBuilder
    private var panelLayer: some View {
        if let shown = visiblePanel {
            IdlePanelOverlay(
                panel: shown,
                openness: abs(panelReveal),
                isInteractive: panel != nil,
                phase: model.timer.phase,
                modeRows: modeRows,
                accent: LiquidPalette.forPhase(shown == .mode ? pickedPhase : model.timer.phase).surface,
                timerPosition: $timerPosition,
                modePosition: $modePosition,
                onSwipeChanged: { panelDrag = $0 },
                onSwipeEnded: settlePanel(predictedTranslation:),
                onTimerSettled: applyMinutes(atRow:),
                onModeSettled: applyMode(atRow:),
                onClose: closePanel
            )
            .transition(.opacity)
        }
    }

    /// Puts both wheels on the current choices before a picker is shown.
    private func syncWheels() {
        timerPosition = Double(model.settings.minutes(for: model.timer.phase) - PomodoroSettings.minuteRange.lowerBound)
        modePosition = Double(model.timer.phase.pickerIndex)
    }

    private func settlePanel(predictedTranslation: CGFloat) {
        let target = PanelSwipe.settle(from: panel, predictedTranslation: predictedTranslation, distance: panelDistance)
        withAnimation(panelAnimation) {
            panel = target
            panelDrag = 0
        }
    }

    private func openPanel(_ newPanel: IdlePanel) {
        guard model.timer.state == .idle, !isTurningOver else { return }
        syncWheels()
        withAnimation(panelAnimation) {
            panel = newPanel
            panelDrag = 0
        }
    }

    private func closePanel() {
        guard panel != nil || panelDrag != 0 else { return }
        isSwipingPanel = false
        withAnimation(panelAnimation) {
            panel = nil
            panelDrag = 0
        }
    }

    private var panelAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.14)
    }

    private func applyMinutes(atRow row: Int) {
        var settings = model.settings
        settings.setMinutes(row + PomodoroSettings.minuteRange.lowerBound, for: model.timer.phase)
        model.updateSettings(settings)
    }

    private func applyMode(atRow row: Int) {
        let order = SessionPhase.pickerOrder
        model.selectPhase(order[row.clamped(to: 0...(order.count - 1))])
    }

    // MARK: - Welcome

    /// The first launch's welcome card, over the dimmed glass. Nothing else responds until it's done.
    @ViewBuilder
    private var welcomeLayer: some View {
        if !onboarding.hasWelcomed {
            ZStack {
                Color.black.opacity(0.55)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                WelcomeCard(onContinue: finishWelcome)
            }
            .transition(.opacity)
        }
    }

    /// Debug builds only: forgets what's been taught, so the welcome card and every hint show again.
    /// The system remembers the notification answer, so Continue won't ask a second time.
    private func resetOnboarding() {
        #if DEBUG
            isShowingDurations = false
            setSessionControls(false)
            withAnimation(.easeInOut(duration: 0.4)) { onboarding = OnboardingProgress() }
        #endif
    }

    /// Asks for alerts while the phone is still upright, then hands over to the glass.
    private func finishWelcome() {
        Task {
            await model.requestAlertPermission()
            withAnimation(.easeInOut(duration: 0.4)) { onboarding.finishWelcome() }
        }
    }

    // MARK: - History sidebar

    private var historyWidth: CGFloat {
        min(screenFrame.width * 0.86, 380)
    }

    @ViewBuilder
    private var historyLayer: some View {
        let width = historyWidth
        let offset = min(0, historyDrag)
        let reveal = width > 0 ? 1 + offset / width : 0

        if isShowingHistory {
            Color.black.opacity(0.5 * reveal)
                .ignoresSafeArea()
                .onTapGesture { setHistory(false) }
                .accessibilityHidden(true)
                .transition(.opacity)

            HistoryPanel(onDone: { setHistory(false) })
                .frame(width: width)
                .offset(x: offset)
                .simultaneousGesture(closeHistoryDrag)
                .transition(.move(edge: .leading))
        }
    }

    private var closeHistoryDrag: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .global)
            .onChanged { value in
                // Leave vertical drags to the list.
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                historyDrag = min(0, value.translation.width)
            }
            .onEnded { value in
                let closes =
                    historyDrag < -historyWidth / 3
                    || (historyDrag < 0 && value.predictedEndTranslation.width < -historyWidth / 2)
                setHistory(!closes)
            }
    }

    private func setHistory(_ isShowing: Bool) {
        withAnimation(.spring(duration: 0.35)) {
            isShowingHistory = isShowing
            historyDrag = 0
        }
    }

    // MARK: - Motion

    /// Gravity relative to the hourglass as it's currently drawn.
    private var orientedGravity: Gravity {
        model.isTurnedOver ? motion.gravity.turnedOver : motion.gravity
    }

    /// Runs outside view updates, so starting the timer here doesn't mutate state mid-render.
    private func watchMotion() async {
        while !Task.isCancelled {
            let now = Date.now
            if flipDetector.update(gravity: orientedGravity, at: now), !isTurningOver, onboarding.hasWelcomed {
                if model.timer.state == .idle {
                    onboarding.learn(.flip)
                }
                model.flip()
            }
            if let change = sidewaysDetector.update(gravity: orientedGravity, at: now) {
                handleSideways(change)
            }
            if isLyingDown, abs(orientedGravity.x) > sidewaysDetector.threshold,
                (orientedGravity.x > 0) != isRightEdgeDown
            {
                isRightEdgeDown = orientedGravity.x > 0
            }
            if shakeDetector.update(acceleration: motion.acceleration, at: now),
                model.timer.state != .idle, !isShowingDurations, !isShowingHistory, !isConfirmingReset,
                !isShowingSessionControls, !isLyingDown
            {
                isConfirmingReset = true
            }
            try? await Task.sleep(for: Self.motionCheckInterval)
        }
    }

    /// Laying the phone on its side pauses a running session, like laying a real hourglass down;
    /// standing it back up resumes it. A session paused some other way stays paused.
    private func handleSideways(_ change: SidewaysDetector.Change) {
        switch change {
        case .turnedSideways:
            isRightEdgeDown = orientedGravity.x > 0
            isLyingDown = true
            guard model.timer.isRunning, !isTurningOver else { return }
            model.pause()
            isPausedSideways = true
            onboarding.learn(.sideways)
            isShowingSessionControls = false
            hideTime()
        case .turnedUpright:
            isLyingDown = false
            guard isPausedSideways else { return }
            isPausedSideways = false
            model.resume()
        }
    }
}

#Preview {
    TimerScreen()
        .modelContainer(for: FocusSession.self, inMemory: true)
}
