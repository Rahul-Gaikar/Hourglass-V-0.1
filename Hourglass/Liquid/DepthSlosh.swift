import Foundation

/// The liquid lagging behind the glass when the glass moves towards or away from the viewer, as when
/// it draws in, ready to spin. Like gently pushing a glass of water away from you: the water stays
/// behind for a moment and climbs the near wall, then rocks back and settles in a few soft wobbles.
///
/// Seen from the front only the near wall shows, so the lag reads as the surface rising and falling.
/// A plain value with no actor isolation, so it can be tested and advanced inside the renderer.
struct DepthSlosh: Sendable {
    /// About 1.8 wobbles a second: a glass of water held in the hand.
    static let stiffness = 128.0
    /// Light damping, so it rocks back a couple of times before it's still.
    static let damping = 3.6
    /// How far the surface climbs, as a share of the glass's height, per unit of lag.
    static let heaveGain = 0.025
    /// How much the movement roughens the surface.
    static let rippleGain = 0.15

    /// How far the glass is moved away from the viewer, as last seen: 0 at rest, 1 drawn in.
    private var glassDepth: Double?
    /// Where the liquid is in that same depth, trailing the glass.
    private var liquidDepth = 0.0
    private var velocity = 0.0

    /// Follows the glass to `depth` over `seconds`. The first call puts the liquid where the glass is.
    mutating func step(towardDepth depth: Double, seconds: Double) {
        guard glassDepth != nil else {
            glassDepth = depth
            liquidDepth = depth
            return
        }
        glassDepth = depth
        // Small fixed steps keep it stable through dropped frames; a long gap (back from the
        // background) is capped rather than replayed.
        var remaining = seconds.clamped(to: 0...0.1)
        while remaining > 0 {
            let dt = min(remaining, 1.0 / 240)
            let acceleration = -Self.stiffness * (liquidDepth - depth) - Self.damping * velocity
            velocity += acceleration * dt
            liquidDepth += velocity * dt
            remaining -= dt
        }
    }

    /// Puts the liquid straight back with the glass (used when Reduce Motion is on).
    mutating func settle(atDepth depth: Double) {
        glassDepth = depth
        liquidDepth = depth
        velocity = 0
    }

    /// How far the liquid trails the glass: positive while the glass has moved away and the liquid
    /// hasn't caught up, so it's pressed against the near wall.
    var lag: Double {
        (glassDepth ?? liquidDepth) - liquidDepth
    }

    /// How far the visible surface climbs, as a share of the glass's height (negative: it dips).
    var heave: Double {
        lag * Self.heaveGain
    }

    /// Extra roughness on the surface while the liquid is moving, 0...1.
    var ripple: Double {
        min(1, abs(velocity) * Self.rippleGain)
    }
}
