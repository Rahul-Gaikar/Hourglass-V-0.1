import SwiftUI

/// Everything drawn over the glass: the time, the card pulled up from the bottom (the plan between
/// sessions, the session controls during one), and the landscape labels while the phone lies on its side.
///
/// It turns with the hourglass when the phone has been flipped over to start, so it always reads
/// the right way up and "the bottom" is wherever the user's thumb is. It covers the whole display
/// and keeps the same clearance at both ends, so turning it never shifts it.
struct SessionOverlay: View {
    let model: TimerModel
    /// The time shows briefly after a tap while running.
    let isShowingTime: Bool
    @Binding var isShowingControls: Bool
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
    /// A tap on the pull-up strip counts as a tap on the glass.
    let onTap: () -> Void
    let onPickPlan: (_ minutes: Int?) -> Void
    let onDurations: () -> Void
    let onStart: () -> Void
    let onHistory: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Upward travel while pulling the card open, or downward travel while dragging it closed.
    @State private var controlsDrag: CGFloat = 0
    @State private var cardHeight: CGFloat = 300

    /// Height of the strip along the bottom that the card is pulled up from.
    private static let pullStripHeight: CGFloat = 120
    /// Gap between the card and the screen's edges.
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
                controlsLayer
            }
        }
        .frame(width: size.width, height: size.height)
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

    /// A one-time hint just above the pull-up strip, out of the way of the time and the card.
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

    private var controlsLayer: some View {
        let reveal = controlsReveal
        return ZStack(alignment: .bottom) {
            // Dims the liquid behind the card; a tap closes it.
            Color.black
                .opacity(0.5 * reveal)
                .contentShape(.rect)
                .onTapGesture { setControls(false) }
                .allowsHitTesting(isShowingControls)
                .accessibilityHidden(true)

            if !isShowingControls {
                Color.clear
                    .frame(height: Self.pullStripHeight)
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                    .onTapGesture(perform: onTap)
                    .gesture(openDrag)
                    .accessibilityHidden(true)
            }

            card
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    cardHeight = $0
                }
                .padding(Self.cardMargin)
                .offset(y: (1 - reveal) * (cardHeight + Self.cardMargin * 2))
                .opacity(reveal > 0 ? 1 : 0)
                .gesture(closeDrag)
                .allowsHitTesting(isShowingControls)
                .accessibilityHidden(!isShowingControls)
                .accessibilityAction(.escape) { setControls(false) }
        }
    }

    @ViewBuilder
    private var card: some View {
        if isInSession {
            SessionControls(
                timer: timer,
                plan: model.plan,
                settings: model.settings,
                tip: onboarding.sessionCardTip,
                onRestart: { model.restart() },
                onPauseResume: { model.timer.isRunning ? model.pause() : model.resume() },
                onSkip: { model.skip() },
                onHistory: onHistory
            )
        } else {
            PlanCard(
                timer: timer,
                plan: model.plan,
                settings: model.settings,
                onPickPlan: onPickPlan,
                onDurations: onDurations,
                onStart: onStart,
                onHistory: onHistory
            )
        }
    }

    private var openDrag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { controlsDrag = max(0, -$0.translation.height) }
            .onEnded { value in
                let opens =
                    -value.translation.height > cardHeight / 3
                    || -value.predictedEndTranslation.height > cardHeight / 2
                setControls(opens)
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
