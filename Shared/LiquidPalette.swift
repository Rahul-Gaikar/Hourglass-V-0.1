import SwiftUI

/// Liquid colours for a phase: warm amber for focus, blue for a short break, purple for a long one.
struct LiquidPalette: Sendable {
    let surface: Color
    let depth: Color

    static func forPhase(_ phase: SessionPhase) -> LiquidPalette {
        switch phase {
        case .focus:
            LiquidPalette(
                surface: Color(red: 1.00, green: 0.76, blue: 0.32),
                depth: Color(red: 0.95, green: 0.34, blue: 0.16)
            )
        case .shortBreak:
            LiquidPalette(
                surface: Color(red: 0.40, green: 0.85, blue: 1.00),
                depth: Color(red: 0.10, green: 0.42, blue: 0.95)
            )
        case .longBreak:
            LiquidPalette(
                surface: Color(red: 0.80, green: 0.62, blue: 1.00),
                depth: Color(red: 0.45, green: 0.22, blue: 0.92)
            )
        }
    }
}
