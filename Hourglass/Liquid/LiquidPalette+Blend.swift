import SwiftUI

extension SessionPhase {
    /// The order phases are listed in the mode picker, top to bottom. Colours blend along it too,
    /// so dragging between neighbours fades smoothly from one liquid to the next.
    static let pickerOrder: [SessionPhase] = [.longBreak, .focus, .shortBreak]

    var pickerIndex: Int {
        Self.pickerOrder.firstIndex(of: self) ?? 0
    }
}

extension LiquidPalette {
    /// The colours at a (possibly fractional) position in `SessionPhase.pickerOrder`.
    static func blended(atPickerPosition position: Double) -> LiquidPalette {
        let order = SessionPhase.pickerOrder
        let position = position.clamped(to: 0...Double(order.count - 1))
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, order.count - 1)
        let from = forPhase(order[lower])
        let to = forPhase(order[upper])
        let amount = position - Double(lower)
        guard amount > 0.001, lower != upper else { return from }
        return LiquidPalette(
            surface: from.surface.mix(with: to.surface, by: amount),
            depth: from.depth.mix(with: to.depth, by: amount)
        )
    }
}
