import CoreGraphics
import Foundation
import Testing

@testable import Hourglass

struct ScreenTouchTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func touch() -> ScreenTouch {
        ScreenTouch(start: start)
    }

    @Test func smallDriftStaysUndecided() {
        var touch = touch()
        #expect(touch.moved(across: 4, up: 5, canSwipe: true, canPullUp: true) == .undecided)
    }

    @Test func sidewaysIsASwipeWhereverItStarts() {
        var touch = touch()
        #expect(touch.moved(across: -40, up: 6, canSwipe: true, canPullUp: true) == .swipe)
    }

    @Test func upIsAPullUpWhereverItStarts() {
        var touch = touch()
        #expect(touch.moved(across: 3, up: 30, canSwipe: true, canPullUp: true) == .pullUp)
    }

    @Test func downOrUnavailableGesturesAreIgnored() {
        var down = touch()
        #expect(down.moved(across: 0, up: -30, canSwipe: true, canPullUp: true) == .ignored)
        var noPicker = touch()
        #expect(noPicker.moved(across: 40, up: 0, canSwipe: false, canPullUp: true) == .ignored)
        var noCard = touch()
        #expect(noCard.moved(across: 0, up: 40, canSwipe: true, canPullUp: false) == .ignored)
    }

    @Test func theFirstDecisionStands() {
        var touch = touch()
        touch.moved(across: 0, up: 30, canSwipe: true, canPullUp: true)
        #expect(touch.moved(across: 200, up: 30, canSwipe: true, canPullUp: true) == .pullUp)
    }

    @Test func aHoldIsntUndoneByMovingAfterwards() {
        var touch = touch()
        touch.recogniseHold()
        #expect(touch.kind == .hold)
        // Spinning the glass moves the finger a long way.
        #expect(touch.moved(across: 120, up: 80, canSwipe: true, canPullUp: true) == .hold)
    }

    @Test func aTouchThatAlreadyMovedIsntAHold() {
        var touch = touch()
        touch.moved(across: 40, up: 0, canSwipe: true, canPullUp: true)
        touch.recogniseHold()
        #expect(touch.kind == .swipe)
    }

    @Test func aQuickLiftIsATapButALongerOneIsnt() {
        let touch = touch()
        #expect(touch.isTap(endedAt: start.addingTimeInterval(0.2), canHold: true))
        // The ring was showing: letting go cancels the hold instead.
        #expect(!touch.isTap(endedAt: start.addingTimeInterval(0.6), canHold: true))
        // During a session there's no hold, so any still lift is a tap.
        #expect(touch.isTap(endedAt: start.addingTimeInterval(0.6), canHold: false))
    }

    @Test func theRingFillsFromItsDelayToTheHold() {
        #expect(ScreenTouch.ringProgress(heldFor: 0.2) == 0)
        #expect(abs(ScreenTouch.ringProgress(heldFor: 0.65) - 0.5) < 1e-9)
        #expect(ScreenTouch.ringProgress(heldFor: 1.0) == 1)
        #expect(ScreenTouch.ringProgress(heldFor: 2.0) == 1)
    }

    @Test func theLensGrowsInWithAFade() {
        let appears = ScreenTouch.ringDelay
        #expect(ScreenTouch.ringOpacity(heldFor: 0.2) == 0)
        #expect(ScreenTouch.ringScale(heldFor: appears) == ScreenTouch.ringInScale)
        // Halfway through growing in it's well on its way (eased out), but not there yet.
        let midway = appears + ScreenTouch.ringFadeIn / 2
        #expect(ScreenTouch.ringOpacity(heldFor: midway) > 0.8)
        #expect(ScreenTouch.ringOpacity(heldFor: midway) < 1)
        #expect(ScreenTouch.ringScale(heldFor: midway) < 1)
        // Fully in, and still while the rim fills.
        #expect(ScreenTouch.ringOpacity(heldFor: 0.8) == 1)
        #expect(ScreenTouch.ringScale(heldFor: 0.8) == 1)
    }

    @Test func theLensGrowsOutAndFadesAsTheGlassDrawsIn() {
        let done = ScreenTouch.holdDuration
        #expect(ScreenTouch.ringScale(heldFor: done + 0.1) > 1)
        #expect(ScreenTouch.ringOpacity(heldFor: done + 0.1) < 1)
        #expect(ScreenTouch.ringOpacity(heldFor: done + ScreenTouch.ringFadeOut) == 0)
        #expect(ScreenTouch.ringScale(heldFor: done + ScreenTouch.ringFadeOut) == ScreenTouch.ringOutScale)
    }

    @Test func lettingGoEarlyShrinksTheLensAwayFromWhereItWas() {
        let released = 0.6
        let atRelease = ScreenTouch.ring(heldFor: released, releasedAfter: released)
        #expect(atRelease == ScreenTouch.ring(heldFor: released))
        let later = ScreenTouch.ring(heldFor: released + 0.1, releasedAfter: released)
        // The rim stops filling, and the lens shrinks as it fades.
        #expect(later.progress == atRelease.progress)
        #expect(later.scale < atRelease.scale)
        #expect(later.opacity < atRelease.opacity)
        #expect(
            ScreenTouch.ring(heldFor: released + ScreenTouch.ringExitDuration, releasedAfter: released).opacity == 0)
        #expect(ScreenTouch.ringLingers(releasedAfter: released) == ScreenTouch.ringExitDuration)
    }

    @Test func lettingGoAfterTheHoldLetsTheLensFinishGrowingOut() {
        let released = ScreenTouch.holdDuration + 0.1
        #expect(ScreenTouch.ring(heldFor: 1.2, releasedAfter: released) == ScreenTouch.ring(heldFor: 1.2))
        #expect(abs(ScreenTouch.ringLingers(releasedAfter: released) - (ScreenTouch.ringFadeOut - 0.1)) < 1e-9)
    }

    @Test func aPullOpensWhenFarEnoughOrFlicked() {
        #expect(!ScreenTouch.pullUpOpens(up: 60, predictedUp: 90))
        #expect(ScreenTouch.pullUpOpens(up: 120, predictedUp: 120))
        #expect(ScreenTouch.pullUpOpens(up: 60, predictedUp: 200))
    }
}
