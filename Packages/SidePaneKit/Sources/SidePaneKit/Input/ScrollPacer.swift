import Foundation

public struct ScrollPacer: Sendable {
    private var pendingX = 0.0
    private var pendingY = 0.0

    public init() {}

    public var isIdle: Bool { abs(pendingX) < 1 && abs(pendingY) < 1 }

    public mutating func add(deltaX: Float, deltaY: Float) {
        guard deltaX.isFinite, deltaY.isFinite else { return }
        pendingX = Self.clamped(pendingX + Double(deltaX))
        pendingY = Self.clamped(pendingY + Double(deltaY))
    }

    public mutating func tick(elapsedNanoseconds: UInt64) -> (x: Int32, y: Int32) {
        let fraction = 1 - exp(-Double(elapsedNanoseconds) / InputConstants.scrollPacerTimeConstantNanoseconds)
        return (Self.release(&pendingX, fraction: fraction), Self.release(&pendingY, fraction: fraction))
    }

    private static func release(_ pending: inout Double, fraction: Double) -> Int32 {
        guard abs(pending) >= 1 else { return 0 }
        let amount = abs(pending) <= InputConstants.scrollPacerSnapPixels ? pending : pending * fraction
        var whole = amount.rounded(.towardZero)
        if whole == 0 { whole = pending < 0 ? -1 : 1 }
        pending -= whole
        return Int32(whole)
    }

    private static func clamped(_ value: Double) -> Double {
        min(max(value, Double(Int32.min)), Double(Int32.max))
    }
}
