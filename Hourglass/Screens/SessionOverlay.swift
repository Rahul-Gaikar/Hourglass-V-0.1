import SwiftUI

/// Everything drawn over the glass: the time, the chip and dock swiped up from the bottom (and the
/// plan card the dock's Session button opens), the history sheet, and the landscape labels while
/// the phone lies on its side.
///
/// It turns with the hourglass when the phone has been flipped over to start, so it always reads
/// the right way up and "the bottom" is wherever the user's thumb is. It covers the whole display
/// and keeps the same clearance at both ends, so turning it never shifts it.
struct SessionOverlay: View {
    let model: TimerModel
    /// The time shows briefly after a tap while running.
    let isShowingTime: Bool
    @Binding var isShowingControls: Bool
    @Binding var isShowingHistory: Bool
    /// Fades the header out while an idle picker slides in.
    let headerOpacity: Double
    /// The phone is on its side.
    let isLyingDown: Bool
    /// Turning upright will resume (the session was paused by turning sideways).
    let resumesWhenUpright: Bool
    /// Which edge is down while lying on its side, in the overlay's own frame.
    let isRightEdgeDown: Bool
    /// What to teach: the start lines under the idle time, a hint over the glass, the card's tip.
    let onboarding: OnboardingProgress
    /// Between sessions the plan card can be pulled up (not while a picker is out or the glass is turning).
    let allowsPlanCard: Bool
    let onPickPlan: (_ minutes: Int?) -> Void
    let onDurations: () -> Void
    let onStart: () -> Void
    let onHistory: () -> Void

    /// Upward travel while pulling the card open (from anywhere on the screen, so the screen tracks
    /// it), or downward travel while dragging it closed.
    @Binding var controlsDrag: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cardHeight: CGFloat = 300
    /// The dock's Session button has swapped the dock for the plan card.
    @State private var isShowingPlan = false
    /// Reset or Skip is asking first, in the dock's place.
    @State private var confirmation: ControlConfirmation?
    /// How far a finger has dragged the history sheet down.
    @State private var historyDrag: CGFloat = 0
    @State private var historySheetHeight: CGFloat = 0

    /// Gap between the card and the screen's sides.
    private static let cardMargin: CGFloat = 8

    var body: some View {
        // The outer reader still sees the safe area; the inner one covers the whole display.
        GeometryReader { outer in
            let clearance = max(outer.safeAreaInsets.top, outer.safeAreaInsets.bottom)
            GeometryReader { proxy in
                content(size: proxy.size, clearance: clearance)
            }
            .ignoresSafeArea()
            .rotationEffect(.degrees(model.isTurnedOver ? 180 : 0))
        }
        .animation(.easeInOut(duration: 0.3), value: showsHeader)
        .animation(.easeInOut(duration: 0.35), value: showsSideways)
    }

    private func content(size: CGSize, clearance: CGFloat) -> some View {
        ZStack {
            if showsSideways {
                sideways(in: size)
                    .transition(.opacity)
            } else {
                VStack {
                    if showsHeader {
                        header
                            .transition(.opacity)
                    }
                    Spacer()
                }
                .padding(.top, clearance + 8)
                .opacity(headerOpacity)
                .allowsHitTesting(false)
            }

            if !showsSideways {
                hintLayer(clearance: clearance)
            }

            if !showsSideways, isInSession || allowsPlanCard || isShowingControls {
                controlsLayer(clearance: clearance)
            }

            historyLayer(size: size, clearance: clearance)
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: isShowingControls) { _, isShowing in
            if !isShowing {
                isShowingPlan = false
                confirmation = nil
            }
        }
    }

    private var timer: PomodoroTimer {
        model.timer
    }

    private var isInSession: Bool {
        timer.state != .idle
    }

    private var showsSideways: Bool {
        isLyingDown && !timer.isRunning && isInSession
    }

    private var showsHeader: Bool {
        !timer.isRunning || isShowingTime || isShowingControls || controlsDrag > 0
    }

    // MARK: - Header

    private var header: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !timer.isRunning)) { context in
            VStack(spacing: 4) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.6))
                Text(TimeLabel.text(for: timer.remaining(at: context.date)))
                    .font(.system(size: 64, weight: .thin, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                if timer.state == .idle {
                    VStack(spacing: 2) {
                        ForEach(Array(onboarding.startLines.enumerated()), id: \.offset) { index, line in
                            if index == 0 {
                                Label(line, systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                            } else {
                                Text(line)
                            }
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
                } else {
                    Text("remaining")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            // Keeps the text readable over bright liquid without a backing panel.
            .shadow(color: .black.opacity(0.45), radius: 12)
        }
        .accessibilityHidden(true)
    }

    private var title: String {
        if let plan = model.plan, plan.isComplete, timer.state == .idle {
            return "PLAN COMPLETE"
        }
        let phase = (model.plan?.progressLine(phase: timer.phase) ?? timer.phase.title).uppercased()
        switch timer.state {
        case .idle:
            return phase
        case .paused:
            return "\(phase) · PAUSED"
        case .running:
            return controlsReveal > 0 ? "\(phase) · RUNNING" : phase
        }
    }

    // MARK: - Hints

    /// A one-time hint near the bottom, out of the way of the time and the card.
    private func hintLayer(clearance: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let hint = onboarding.hint(for: timer, at: context.date)
            let isClear = !isShowingTime && controlsReveal == 0 && headerOpacity == 1
            VStack {
                Spacer()
                if let hint, isClear {
                    HintCapsule(hint: hint)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.bottom, clearance + 28)
            .animation(.easeInOut(duration: 0.5), value: isClear ? hint : nil)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Lying on its side

    /// Laid out for landscape, then turned so it reads the right way up with the phone on its side.
    private func sideways(in size: CGSize) -> some View {
        SidewaysPausedLabels(remaining: timer.remaining(at: .now), showsResumeHint: resumesWhenUpright)
            .frame(width: size.height, height: size.width)
            .rotationEffect(.degrees(isRightEdgeDown ? -90 : 90))
            .position(x: size.width / 2, y: size.height / 2)
            .allowsHitTesting(false)
    }

    // MARK: - Controls card

    /// 0 closed, 1 fully open; follows the finger mid-drag.
    private var controlsReveal: CGFloat {
        let height = max(cardHeight, 1)
        let travel = max(0, controlsDrag) / height
        return (isShowingControls ? 1 - travel : travel).clamped(to: 0...1)
    }

    /// Room under the dock: clear of the home indicator, never on the edge iOS uses for Home.
    private func bottomGap(clearance: CGFloat) -> CGFloat {
        isShowingPlan ? Self.cardMargin : max(clearance - 4, 16)
    }

    private func controlsLayer(clearance: CGFloat) -> some View {
        let reveal = controlsReveal
        let gap = bottomGap(clearance: clearance)
        return ZStack(alignment: .bottom) {
            // Shades the liquid a little behind the dock; a tap off it puts it away.
            Color.black
                .opacity((isShowingPlan ? 0.5 : 0.2) * reveal)
                .contentShape(.rect)
                .onTapGesture { setControls(false) }
                .allowsHitTesting(isShowingControls)
                .accessibilityHidden(true)

            card
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    cardHeight = $0
                }
                .padding(.horizontal, isShowingPlan ? Self.cardMargin : 16)
                .padding(.bottom, gap)
                .offset(y: (1 - reveal) * (cardHeight + gap + 20))
                .opacity(reveal > 0 ? 1 : 0)
                .gesture(closeDrag)
                .allowsHitTesting(isShowingControls)
                .accessibilityHidden(!isShowingControls)
                .accessibilityAction(.escape) { setControls(false) }
        }
    }

    @ViewBuilder
    private var card: some View {
        if isShowingPlan, !isInSession {
            PlanCard(
                timer: timer,
                plan: model.plan,
                settings: model.settings,
                onPickPlan: onPickPlan,
                onDurations: onDurations,
                onStart: onStart,
                onHistory: onHistory
            )
            .transition(.blurReplace)
        } else {
            VStack(spacing: 10) {
                if onboarding.showsControlsNote, confirmation == nil {
                    controlsNote
                }
                StatusChip(timer: timer, plan: model.plan, settings: model.settings, onHistory: onHistory)
                if let confirmation {
                    ConfirmationCard(
                        confirmation: confirmation,
                        onConfirm: { confirm(confirmation.action) },
                        onCancel: { setConfirmation(nil) }
                    )
                    .transition(.blurReplace)
                } else {
                    dock
                        .transition(.blurReplace)
                }
            }
            .transition(.blurReplace)
        }
    }

    /// Shown until the controls have been put away once.
    private var controlsNote: some View {
        Text(
            "\(Text("Your controls live down here.").fontWeight(.semibold)) Swipe up to bring them in, swipe down to put them away. A tap only shows the clock."
        )
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.9))
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }

    /// Idle: Session and Start (History is the chip's). In a session, the same three in the same
    /// places whether running or paused; only the middle one changes.
    private var dock: some View {
        if timer.state == .idle {
            return ControlsDock(
                leading: .init(title: "Session", systemImage: "slider.horizontal.3") {
                    withAnimation(.spring(duration: 0.4, bounce: 0.1)) { isShowingPlan = true }
                },
                primary: .init(
                    title: "Start \(timer.phase.title.lowercased())", systemImage: "play.fill", action: onStart)
            )
        }
        return ControlsDock(
            leading: .init(title: "Reset", systemImage: "arrow.counterclockwise") { ask(.reset) },
            primary: timer.isRunning
                ? .init(title: "Pause", systemImage: "pause.fill") { model.pause() }
                : .init(title: "Resume", systemImage: "play.fill") { model.resume() },
            trailing: .init(
                title: timer.nextPhase == .focus ? "Skip to focus" : "Skip to break",
                systemImage: "forward.end.fill"
            ) { ask(.skip) }
        )
    }

    /// Asks first during a session (the question takes the dock's place); otherwise just does it.
    private func ask(_ action: ControlConfirmation.Action) {
        let now = Date.now
        let question =
            switch action {
            case .reset: ControlConfirmation.reset(timer, at: now)
            case .skip: ControlConfirmation.skip(timer, at: now)
            }
        if let question {
            setConfirmation(question)
        } else {
            perform(action)
        }
    }

    private func confirm(_ action: ControlConfirmation.Action) {
        setConfirmation(nil)
        perform(action)
    }

    private func perform(_ action: ControlConfirmation.Action) {
        switch action {
        case .reset: model.reset()
        case .skip: model.skip()
        }
    }

    private func setConfirmation(_ question: ControlConfirmation?) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.1)) {
            confirmation = question
        }
    }

    // MARK: - History

    @ViewBuilder
    private func historyLayer(size: CGSize, clearance: CGFloat) -> some View {
        let maxHeight = size.height - clearance - 12
        let height = historySheetHeight > 0 ? historySheetHeight : maxHeight
        let drag = max(0, historyDrag)
        if isShowingHistory {
            Color.black
                .opacity(0.5 * (1 - drag / max(height, 1)))
                .contentShape(.rect)
                .onTapGesture { setHistory(false) }
                .accessibilityHidden(true)
                .transition(.opacity)

            VStack {
                Spacer(minLength: 0)
                HistorySheet(dragGesture: closeHistoryDrag(height: height), onDone: { setHistory(false) })
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { historySheetHeight = $0 }
                    // Only as tall as it needs, resting on the bottom edge, never past the top.
                    .frame(maxHeight: maxHeight, alignment: .bottom)
                    .offset(y: drag)
            }
            .transition(.move(edge: .bottom))
            .accessibilityAction(.escape) { setHistory(false) }
        }
    }

    private func closeHistoryDrag(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { historyDrag = max(0, $0.translation.height) }
            .onEnded { value in
                let closes =
                    value.translation.height > height / 4 || value.predictedEndTranslation.height > height / 2
                setHistory(!closes)
            }
    }

    private func setHistory(_ isShowing: Bool) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.08)) {
            isShowingHistory = isShowing
            historyDrag = 0
        }
    }

    private var closeDrag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { controlsDrag = max(0, $0.translation.height) }
            .onEnded { value in
                let closes =
                    value.translation.height > cardHeight / 3
                    || value.predictedEndTranslation.height > cardHeight / 2
                setControls(!closes)
            }
    }

    private func setControls(_ isShowing: Bool) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.12)) {
            isShowingControls = isShowing
            controlsDrag = 0
        }
    }
}
