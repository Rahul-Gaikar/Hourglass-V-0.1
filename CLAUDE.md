# CLAUDE.md — Hourglass

Shared context for everyone (humans and Claude sessions) working on this repo.
Claude reads this file automatically at the start of every session, so **keep it current**:
when a decision is made, record it here in the same commit as the change.

---

## 1. Project

**Hourglass (v0.1)** — an immersive pomodoro timer for iPhone.

> Claude must not invent answers to anything marked TODO — ask instead.

- **What it is:** a pomodoro (focus / break) timer where the whole iPhone screen *is* the hourglass.
  The hourglass is rendered in Apple's **Liquid Glass** style and holds a **liquid, not sand**, which
  drains from the top bulb to the bottom as time passes.
- **Who it's for:** TODO — target users.
- **v0.1 scope:**
  - Liquid hourglass that **reacts to tilt** (device motion) and drains with elapsed time.
  - **Flip the phone upside down to start** a session, like turning a real hourglass (with a tap
    fallback for accessibility).
  - Pomodoro cycle: focus → short break, long break every N focus sessions; **custom durations**.
  - **Local notification** when a session ends while the app is in the background.
  - **Live Activity** countdown on the Lock Screen / Dynamic Island.
  - **Session history** of completed pomodoros, stored on-device (SwiftData).
- **Out of scope for v0.1:** TODO (proposed: accounts, cloud sync, iPad-specific layout, Apple Watch).

## 2. Team

| Who | Role / areas owned |
|-----|--------------------|
| Rahul (`Rahul-Gaikar`, repo owner) | TODO |
| TODO (collaborator) | TODO |

## 3. Tech stack

TODO — record each choice with a one-line reason in the decision log (§7).

- Platform: **native iOS**, minimum **iOS 26.0** (required for native Liquid Glass APIs), iPhone (portrait only) + iPad (template default — revisit).
- Language / framework: **Swift 6** (strict concurrency) + **SwiftUI**.
- Project generation: **XcodeGen** — `project.yml` is the source of truth; `Hourglass.xcodeproj` is generated and git-ignored.
- Tests: **Swift Testing** (`HourglassTests` target, hosted in the app).
- Lint / format: **swift-format** (ships with Xcode; config in `.swift-format`).
- CI: **GitHub Actions** on `macos-15` — lint, generate, build, test on every push.
- Package manager: **Swift Package Manager** (declared in `project.yml` when needed).
- Database: **SwiftData**, on-device only (session history). Schema v1 = `FocusSession { endedAt, duration }`; any change to it needs a `VersionedSchema` + migration plan.
- Auth / backend: TODO (none proposed for v0.1).
- Distribution: TestFlight → App Store. Needs an Apple Developer account; bundle ID prefix `app.hourglass` is a placeholder (TODO: confirm).

**Layout**
```
project.yml            # XcodeGen spec (targets, settings, schemes)
Hourglass/App/         # app entry point
Hourglass/Screens/     # the screen, its overlay, the chip and dock, cards and sheets (TimerScreen, SessionOverlay, StatusChip, ControlsDock, ConfirmationCard, PlanCard, HistorySheet)
Hourglass/Timer/       # pomodoro state machine + settings (pure, no UI)
Hourglass/Onboarding/  # what's been taught and tried: welcome card + one-time gesture hints (pure, no UI)
Hourglass/Liquid/      # hourglass geometry, slosh physics, Canvas renderer, glass view
Hourglass/Motion/      # Core Motion gravity reader, flip detection
Hourglass/Notifications/ # end-of-session local notification (behind a protocol for tests)
Hourglass/LiveActivity/  # starts/updates/ends the Live Activity (behind a protocol for tests)
Hourglass/History/     # SwiftData FocusSession model, recorder (behind a protocol), per-day summary
HourglassWidgets/      # widget extension: Lock Screen + Dynamic Island Live Activity UI
Shared/                # compiled into BOTH the app and the widget (activity attributes, phase, palette, time label)
Hourglass/Resources/   # asset catalog
HourglassTests/        # unit tests (Swift Testing)
.github/workflows/     # CI
```

## 4. Commands

Keep this list accurate; Claude uses it to verify work. All require macOS with **Xcode 26+** (iOS 26 SDK).

```bash
# install:   brew install xcodegen
# generate:  xcodegen generate            # after every pull or project.yml edit
# dev:       open Hourglass.xcodeproj     # then Run (⌘R) on a simulator
# lint:      xcrun swift-format lint --strict --recursive Hourglass HourglassTests HourglassWidgets Shared
# format:    xcrun swift-format format --in-place --recursive Hourglass HourglassTests HourglassWidgets Shared
# test:      xcodebuild test -project Hourglass.xcodeproj -scheme Hourglass -destination 'platform=iOS Simulator,name=<an installed iPhone>'
# build:     same as test, with `build` instead of `test`
```

Typecheck happens as part of build/test (Swift compiler).

## 5. How we work together

We both ship **directly to `main`** — no long-lived feature branches.

1. **Sync before you start and before you push:** `git pull --rebase origin main`.
2. **Small, focused commits.** One logical change per commit; don't touch unrelated files.
3. **Commit messages:** imperative, conventional style — `feat: …`, `fix: …`, `chore: …`,
   `docs: …`, `refactor: …`, `test: …`.
4. **`main` must stay green.** Run lint, typecheck and tests (§4) before pushing.
5. **Never force-push `main`** and never rewrite shared history. On a conflict, rebase locally,
   resolve, re-run checks, then push.
6. **Shout before big moves.** Schema changes, new dependencies, folder restructures or anything
   destructive: tell the other person first.
7. **Update this file** when you add a command, make a stack/architecture decision, or learn a
   gotcha. A stale CLAUDE.md is worse than none.

## 6. Engineering standards

Applies to all code, whether written by a person or by Claude.

**General**
- Correctness over speed. Simple, readable, maintainable over clever.
- Never guess requirements — ask when something is ambiguous.
- Follow the existing architecture; reuse existing components; don't duplicate logic.
- Small, focused files with meaningful names. Comments only where they add value.
- Avoid unnecessary dependencies and over-engineering.

**Quality**
- Type-safe (TypeScript strict mode if/when we use TS).
- Every UI/data flow handles loading, empty, error and edge cases; validate inputs; fail gracefully.
- Add or update tests for important logic.

**Security**
- Never commit secrets. Use env vars; commit only a `.env.example`.
- Validate and sanitise all input; guard against XSS, CSRF and injection.
- Enforce authentication *and* authorization server-side; least privilege everywhere.
- Rate-limit public endpoints where appropriate.

**Performance**
- Don't optimise prematurely, but call out obvious bottlenecks (N+1 queries, large bundles,
  unnecessary re-renders). Memoise only when justified.

**Database**
- Migrations must preserve existing data and have a rollback path. Explain impact in the commit.

**APIs**
- Predictable, consistent, typed, validated and documented.

**UI**
- Responsive, accessible, consistent spacing/typography, reusable components, all interaction states.

**Debugging**
- Find the root cause; no random fixes. Explain why it broke and why the fix works.

### Instructions for Claude
- Before non-trivial changes: brief plan + tradeoffs. Ask for approval only if large or destructive.
- Self-review before finishing: simpler solution? duplication? security? performance? edge cases?
- Never claim something works without verifying it; state uncertainty explicitly.
- When done, report: summary, files changed, key decisions, risks, and (only if useful) next steps.
- Do not put model names or personal details (emails etc.) in commits or code.

## 7. Decision log

Newest first. Format: `YYYY-MM-DD — decision — reason — who`.

- 2026-12-06 — Experiment, not merged: chip and dock (S3 from the design canvas), on branch `experiment/chip-and-dock` to test on a phone before deciding. `main` keeps the earlier controls until it's chosen:
  - A swipe up anywhere brings in a status chip and a dock of three labelled buttons, in every state. A tap only ever shows the clock; it no longer opens anything.
  - Idle: Session · Start. Running: Reset · Pause · Skip. Paused: Reset · Resume · Skip. The same control stays in the same place; only the middle one changes. End session was dropped (Reset and Skip cover it).
  - Reset, not Restart: it puts the hourglass back as it was before the session (same mode, idle), so starting again is turning it over, the app's core action. Icon: the standard `arrow.counterclockwise`. `TimerModel.restart` was removed.
  - The chip shows today's focus, the plan's progress, or "Paused", and is the only way into History, in every state.
  - Reset and Skip always ask first during a session, focus or break (`ControlConfirmation`); the words say what would be lost. Asking only when focus time was at stake felt like it never asked. The question replaces the dock in place, inside the overlay, so it turns with a flipped hourglass (a system dialog wouldn't).
  - Session opens the existing plan card for now; the new session editor (D2) wasn't liked and waits for a redesign.
  - History is now a bottom sheet inside the rotating overlay: a bar per day for the last 7 days (tap one to pick it) and that day's sessions with start and end times. It replaces the left-hand sidebar.
  - The app no longer defers the bottom-edge system gesture: the swipe starts on the glass, never on the edge iOS uses for Home.
  - Onboarding: "Swipe up for controls" shows from the first screen, and a note over the dock explains swipe up / swipe down / tap until the controls are first put away.
  - Who: Rahul.

- 2026-12-04 — Gestures anywhere, and a ring for the hold:
  - One gesture on the whole screen decides what a touch is (`ScreenTouch`): hold still, swipe sideways, drag up, or a quick lift for a tap. The 120 pt pull-up strip is gone: it took touches at the bottom away from the hold, and pull-ups elsewhere did nothing.
  - The hold now takes 1 s (was 0.3 s). From 0.3 s a small Liquid Glass lens forms under the finger and its rim fills clockwise (white, glowing in the mode's colour), with a soft haptic; when it closes there's a firmer one and the glass draws in, ready to spin. Lifting before 0.3 s is a tap; lifting while the ring draws cancels. The lens grows in from half size with a fade, swells and fades out as the glass draws in, and shrinks away if the finger lifts early.
  - While the ring closes the time and words fade to 15% (the screen goes quiet) and stay faded until the turned glass lands.
  - Drawing in moves the glass away from the user, so the liquid trails it: the surface climbs a little, rocks back and settles (`DepthSlosh`), like gently pushing a glass of water away.
  - Picked from the design canvas: ring H3 (glass lens) and nudge F5. H5 (two halves) was tried and dropped.
  - The glass has a rounded waist with nothing drawn across the neck, and the pour fills the neck and narrows as it falls (`LiquidStream`).
  - Who: Rahul.

- 2026-11-29 — Onboarding:
  - Gestures are taught by using them, not with a tutorial. The first launch shows one welcome card: turn the phone over to start, it rings when a session ends, hints will follow.
  - Continue asks for notification permission there, while the phone is upright. Asking on the first start meant the system prompt appeared on a flipped (portrait-locked) phone.
  - Until the first flip, the idle time reads "Turn your phone over to start / or hold the glass and spin it".
  - One hint at a time, in a glass capsule above the pull-up strip, only during the first few sessions. Using the gesture retires its hint: tap/pull up (sessions 1–3, 15–23 s in), pull up to plan (idle, after sessions 1–3), swipe for the wheels (idle, after sessions 2–5). The controls card notes the sideways pause and shake until the sideways pause is tried.
  - Every gesture is also listed at the bottom of the Durations sheet.
  - Progress is saved in UserDefaults (`OnboardingProgress`), so there's no schema change.
  - Who: Rahul.

- 2026-11-29 — Session planning:
  - Between sessions, a tap or a pull up from the bottom opens the plan card, the same spot as the running card. It replaces the old idle sheet; durations moved to a sheet opened from it.
  - A plan is a length (1, 1.5, 2, 3 or 4 h) turned into as many focus sessions as fit with the usual breaks, ending on focus. Each session still starts by turning the hourglass over.
  - Progress counts completed focus sessions only, so picking a mode by hand or skipping doesn't put it out of step. Changing durations recounts the plan and keeps what's done.
  - The plan is saved with the current session in UserDefaults, not SwiftData. Keeping finished plans in history would need a schema change, so it waits until Dinkar has agreed.
  - History opens from the Today row on either card. The left-edge swipe is gone: it clashed with the left-to-right swipe for the mode wheel.
  - Who: Rahul.

- 2026-11-29 — Running session controls:
  - A tap while running shows the time for 4 s instead of pausing.
  - Pulling up from the bottom opens a glass card with Restart, Pause/Resume, Skip and today's summary. Skip doesn't record the session or count it toward the long break. The Sound and Haptics buttons from the mockup are left out until they do something.
  - Laying the phone on its side pauses a running session (`SidewaysDetector`, held 0.3 s), and the liquid may then settle along the side of the bulbs. Standing it upright again resumes, but only if turning sideways was what paused it.
  - Two landscape layouts are under consideration: `SidewaysPausedLabels.layout`.
  - The time, card and landscape labels live in `SessionOverlay`, which turns 180° with a flipped hourglass so it reads correctly and "bottom" follows the user's thumb.
  - Who: Rahul.

- 2026-11-28 — Hold to spin: once a hold is recognised the glass draws in 24 pt from every edge, with its corners kept concentric with the screen (minimum 34 pt), until the turn lands. A turn taken all the way round waits for the finger to lift, then starts in place. The shrink is a per-frame spring inside the `TimelineView` (`GlassTuning`), never a SwiftUI animation: an implicit animation there also animated the rotation reset and looked like a second flip — Rahul.

- 2026-11-28 — Idle swipe pickers: on an idle hourglass, swiping right-to-left slides the glass aside and opens a timer wheel for the current mode; left-to-right opens a mode wheel (Long break · Focus · Short break). Swipe back (or tap off the wheel) to close. The glass follows the finger, and choices apply as each wheel settles. The neck narrows for longer sessions (`HourglassProfile.neckHalfWidth(forMinutes:)`, 25 min = the classic neck), and both neck and colour ease frame by frame (`GlassTuning`). Short break is blue and long break purple. Picking a long break by hand starts a fresh round of focus sessions. Work happens on branch `ux/idle-swipe-pickers` — Rahul.

- 2026-11-28 — Signing: `DEVELOPMENT_TEAM` in `project.yml` is Dinkar's Personal Team (`7GD93R7968`) so the app can run on a physical iPhone. Rahul must set his own team locally (or switch to a shared team) before running on a device — Dinkar.

- 2026-11-20 — Full-bleed hourglass: the glass fills the display edge to edge and is clipped with `ConcentricRectangle` so it follows the iPhone's rounded screen corners; the screen ignores the safe area *before* the flip rotation (so it turns around the display's centre) and the time/controls get the same clearance at both ends. Durations use native wheel pickers (system haptic ticks); controls and panels play `sensoryFeedback` — immersive, native feel — Dinkar.

- 2026-11-19 — The current session (timer + which way up the hourglass is) is saved as JSON in UserDefaults after every change and restored on launch; a session that ended while the app was closed is completed and recorded on the first refresh. Unreadable data starts fresh.
- 2026-11-19 — Session history: each completed *focus* session (breaks aren't kept) is saved to SwiftData with its real end time and length, recorded where the timer advances. A glass "N today" button opens a 7-day History panel inside the rotating screen. If the store can't open, an in-memory store keeps the app usable and the file is left untouched.
- 2026-11-19 — Live Activity: a widget extension (`HourglassWidgets`) shows phase, a system-driven countdown and a draining bar while a session runs or is paused; it ends on reset/completion, goes stale at the end date (shows "Session complete"), and leftovers are cleared on relaunch. Types the app and widget both need live in `Shared/`.
- 2026-11-19 — End-of-session alert: one local notification scheduled for the session's end date whenever the timer runs, cancelled on pause/reset or when the session ends with the app open (no banner over the hourglass). Permission is asked on the first start, not at launch; refusal just means no alerts.
- 2026-11-19 — Custom durations: edited in a glass panel drawn inside the (rotatable) timer screen rather than a sheet, so it reads correctly after a flip; saved as JSON in UserDefaults; changes made mid-session apply from the next session so the liquid never jumps.
- 2026-11-19 — Flip to start: an idle hourglass shows drained; turning the phone over (held ~0.3 s) starts the next session and the UI rotates 180° with it. Flips while running/paused are ignored. iPhone locked to portrait so system rotation doesn't fight the physical flip.
- 2026-11-19 — Generate the Xcode project with XcodeGen and don't commit `.xcodeproj` — avoids `project.pbxproj` merge conflicts with two people pushing to `main`.
- 2026-11-19 — Product: immersive pomodoro timer; liquid (not sand) hourglass, tilt-reactive, flip to start; v0.1 includes custom durations, notifications, Live Activity, history — Dinkar.
- 2026-11-19 — Minimum iOS 26 — use native Liquid Glass APIs instead of maintaining an imitation for older iOS — Dinkar.
- 2026-11-19 — Native iOS with SwiftUI + Swift 6 — native feel, least code, SwiftData available on 17+.
- 2026-11-19 — Work directly on `main`; shared CLAUDE.md as the single source of project context — keep collaboration simple for a two-person team.

## 8. Gotchas / notes

- Never edit `Hourglass.xcodeproj` settings by hand — they're lost on the next `xcodegen generate`. Change `project.yml` instead. New files under `Hourglass/` are picked up automatically after regenerating.
- Claude cloud sessions run on Linux: they can write Swift but can't build or run it. CI (macOS runner) is the check for that work.
- Keep logic out of views: geometry, physics and timer code are plain value types with no actor
  isolation so they're unit-testable and can run inside `Canvas`. Views only wire them together.
- CI uploads a Simulator screenshot (`hourglass-screenshot` artifact) — the quickest way to eyeball
  UI changes made from a Claude cloud session. The Simulator has no motion sensors, so tilt can only
  be judged on a real device.
- Swift Testing: when comparing an **optional** `TimeInterval` in `#expect`, write the expected value as
  `TimeInterval(25 * 60)`, not `25 * 60`. Inside the macro the literal is typed as `Int`, so the check
  fails even though both print as 1500. Non-optional comparisons infer `Double` and are fine.
- `Shared/` is compiled into two targets — keep it free of app-only types (e.g. `PomodoroTimer`). App-only
  conveniences on shared types go in the app (see `Hourglass/LiveActivity/PomodoroTimer+Activity.swift`).
- Don't use `defersSystemGestures` on the bottom edge to grab swipes from it: the controls come from a swipe up on the glass, and the edge belongs to iOS Home.
- Every touch on the glass goes through one `DragGesture(minimumDistance: 0)` and `ScreenTouch`; don't add separate tap, long-press or strip gestures on top, or they'll take touches from it. Time touches with `Date.now`, not `DragGesture.Value.time`: in the Simulator the event's timestamp doesn't match the clock, which hid the hold ring.
- The Simulator has no motion sensors, so to see the sideways pause there, temporarily return a sideways `Gravity` from `MotionProvider.gravity`. Don't commit that.
- To see the welcome card and hints again without reinstalling, use "Reset onboarding (debug only)" at the bottom of the Durations sheet. It's compiled out of release builds and keeps history; the system remembers the notification answer, so only a reinstall shows that prompt again.
- `HourglassWidgets/Info.plist` is generated by XcodeGen from `project.yml` and git-ignored.
- Signing: set `DEVELOPMENT_TEAM` in `project.yml` once we have the team ID (it isn't a secret).
