import SwiftUI

/// The hourglass fills a plain black screen. While a session runs nothing else is shown; a tap
/// anywhere pauses it and brings up the controls sheet. Hold and spin the hourglass (or turn the
/// phone over) to start, swipe in from the left edge for history, and shake to reset.
struct TimerScreen: View {
    /// How often to check for a flip or a shake. Well above human speed, far below the frame rate.
    private static let motionCheckInterval = Duration.milliseconds(50)
    /// Width of the strip along the left edge that a history swipe starts from.
    private static let edgeSwipeWidth: CGFloat = 24

    @State private var model: TimerModel
    @State private var simulation = LiquidSimulation()
    @State private var motion = MotionProvider()
    @State private var flipDetector = FlipDetector()
    @State private var shakeDetector = ShakeDetector()
    @State private var spin = HourglassSpin()
    /// The press-and-hold that starts a spin has been recognised.
    @State private var isHoldingSpin = false
    /// A completed spin is finishing its turn; the session starts when it lands.
    @State private var isTurningOver = false
    @State private var isShowingControls = false
    @State private var isShowingHistory = false
    /// The sheet's History button closes the sheet first, then opens history once it's gone.
    @State private var opensHistoryAfterControls = false
    /// How far a finger has dragged the history sidebar open (positive) or closed (negative).
    @State private var historyDrag: CGFloat = 0
    @State private var isConfirmingReset = false
    @State private var screenFrame = CGRect.zero
    /// The sheet edits this copy; each change is handed to the model, which saves and applies it.
    @State private var draftSettings = PomodoroSettings()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `history` receives completed sessions; pass `nil` (e.g. in previews) to keep none.
    init(history: (any SessionRecording)? = nil) {
        _model = State(initialValue: TimerModel(history: history))
    }

    var body: some View {
        ZStack(alignment: .leading) {
            interactiveHourglass
            historyLayer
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
        .statusBarHidden(model.timer.isRunning)
        .persistentSystemOverlays(model.timer.isRunning ? .hidden : .automatic)
        .sheet(isPresented: $isShowingControls, onDismiss: openHistoryIfRequested) {
            controlsSheet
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
                isShowingControls = false
            }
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
            .gesture(spinGesture.exclusively(before: tapGesture), isEnabled: canSpin)
            .gesture(tapGesture, isEnabled: !canSpin)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hourglass")
            .accessibilityValue(accessibilityStatus)
            .accessibilityHint(model.timer.isRunning ? "Double-tap to pause" : "Double-tap for controls")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { showControls() }
            .accessibilityAction(named: "History") { setHistory(true) }
    }

    private var controlsSheet: some View {
        ControlsSheet(
            phase: model.timer.phase,
            state: model.timer.state,
            settings: $draftSettings,
            appliesNextSession: model.settingsApplyNextSession,
            onPrimary: startOrResume,
            onReset: { model.reset() },
            onHistory: {
                opensHistoryAfterControls = true
                isShowingControls = false
            }
        )
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var feedback: Feedback {
        Feedback(
            isRunning: model.timer.isRunning,
            isHoldingSpin: isHoldingSpin,
            isShowingHistory: isShowingHistory,
            isConfirmingReset: isConfirmingReset
        )
    }

    /// Haptics for the screen's state changes.
    private struct Feedback: ViewModifier {
        let isRunning: Bool
        let isHoldingSpin: Bool
        let isShowingHistory: Bool
        let isConfirmingReset: Bool

        func body(content: Content) -> some View {
            content
                .sensoryFeedback(trigger: isRunning) { _, isRunning -> SensoryFeedback? in
                    isRunning ? .start : .stop
                }
                .sensoryFeedback(.impact(weight: .light), trigger: isHoldingSpin) { _, isHolding in isHolding }
                .sensoryFeedback(.selection, trigger: isShowingHistory)
                .sensoryFeedback(.warning, trigger: isConfirmingReset) { _, isConfirming in isConfirming }
        }
    }

    // MARK: - Hourglass

    /// The per-frame part of the screen: liquid, and the time while the timer isn't running.
    private var liveHourglass: some View {
        TimelineView(.animation) { context in
            let now = context.date
            let timer = model.timer
            let frame = simulation.advance(to: now, gravity: orientedGravity, reduceMotion: reduceMotion)
            ZStack {
                HourglassView(
                    progress: timer.liquidProgress(at: now),
                    isFlowing: timer.isRunning,
                    palette: .forPhase(timer.phase),
                    frame: frame,
                    isTurnedOver: model.isTurnedOver,
                    spin: spin.angle(at: now)
                )
                .ignoresSafeArea()

                VStack {
                    if !timer.isRunning {
                        header(timer: timer, now: now)
                            .transition(.opacity)
                    }
                    Spacer()
                }
                .padding(.top, 8)
                .animation(.easeInOut(duration: 0.3), value: timer.isRunning)
            }
        }
    }

    private func header(timer: PomodoroTimer, now: Date) -> some View {
        VStack(spacing: 4) {
            Text(timer.phase.title.uppercased())
                .font(.footnote.weight(.semibold))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.6))
            Text(TimeLabel.text(for: timer.remaining(at: now)))
                .font(.system(size: 64, weight: .thin, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            if timer.state == .idle {
                Label("Hold and spin to start", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                Text("Paused")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        // Keeps the text readable over bright liquid without a backing panel.
        .shadow(color: .black.opacity(0.45), radius: 12)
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

    /// Spinning only starts a session, so it's only offered between sessions.
    private var canSpin: Bool {
        model.timer.state == .idle && !isTurningOver
    }

    private var tapGesture: some Gesture {
        TapGesture().onEnded(showControls)
    }

    private var spinGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                guard case .second(true, let drag) = value, !isTurningOver else { return }
                isHoldingSpin = true
                guard let drag else { return }
                let centre = CGPoint(x: screenFrame.midX, y: screenFrame.midY)
                if spin.track(touch: drag.location, around: centre) {
                    // Turned all the way over before letting go.
                    releaseSpin()
                }
            }
            .onEnded { _ in
                if isHoldingSpin {
                    releaseSpin()
                }
            }
    }

    private func releaseSpin() {
        isHoldingSpin = false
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

    private func showControls() {
        if model.timer.isRunning {
            model.toggle()
        }
        draftSettings = model.settings
        isShowingControls = true
    }

    private func startOrResume() {
        guard model.timer.state == .idle else {
            model.toggle()
            return
        }
        isShowingControls = false
        if reduceMotion {
            model.toggle()
        } else {
            finishTurn(after: spin.turnOver(at: .now))
        }
    }

    // MARK: - History sidebar

    private var historyWidth: CGFloat {
        min(screenFrame.width * 0.86, 380)
    }

    @ViewBuilder
    private var historyLayer: some View {
        let width = historyWidth
        let offset = isShowingHistory ? min(0, historyDrag) : -width + min(width, max(0, historyDrag))
        let reveal = width > 0 ? 1 + offset / width : 0

        if isShowingHistory || historyDrag > 0 {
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
        } else {
            Color.clear
                .frame(width: Self.edgeSwipeWidth)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .ignoresSafeArea()
                .gesture(openHistoryDrag)
                .accessibilityHidden(true)
        }
    }

    private var openHistoryDrag: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { historyDrag = max(0, $0.translation.width) }
            .onEnded { value in
                let opens =
                    value.translation.width > historyWidth / 3
                    || value.predictedEndTranslation.width > historyWidth / 2
                setHistory(opens)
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

    private func openHistoryIfRequested() {
        guard opensHistoryAfterControls else { return }
        opensHistoryAfterControls = false
        setHistory(true)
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
            if flipDetector.update(gravity: orientedGravity, at: now), !isTurningOver {
                model.flip()
            }
            if shakeDetector.update(acceleration: motion.acceleration, at: now),
                model.timer.state != .idle, !isShowingControls, !isShowingHistory, !isConfirmingReset
            {
                isConfirmingReset = true
            }
            try? await Task.sleep(for: Self.motionCheckInterval)
        }
    }
}

#Preview {
    TimerScreen()
        .modelContainer(for: FocusSession.self, inMemory: true)
}
