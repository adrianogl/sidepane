import Foundation

public enum PencilConversion {
    public static func pressure(force: Double, maximumForce: Double, isTouching: Bool) -> UInt16 {
        guard isTouching else { return 0 }
        guard maximumForce > 0, force > 0, force.isFinite, maximumForce.isFinite else { return UInt16.max }
        return UInt16((clamp(force / maximumForce, 0, 1) * PencilConstants.pressureScale).rounded())
    }

    public static func tilt(altitude: Double, azimuth: Double) -> (x: Int16, y: Int16) {
        let lean = cos(altitude)
        return (quantizedTilt(lean * cos(azimuth)), quantizedTilt(lean * sin(azimuth)))
    }

    public static func rotation(radians: Double) -> UInt16 {
        guard radians.isFinite else { return 0 }
        let turn = 2 * Double.pi
        let normalized = radians.truncatingRemainder(dividingBy: turn)
        let positive = normalized < 0 ? normalized + turn : normalized
        let steps = (positive / turn * PencilConstants.rotationSteps).rounded()
        return UInt16(Int(steps) % Int(PencilConstants.rotationSteps))
    }

    public static func pressure(_ raw: UInt16) -> Double {
        Double(raw) / PencilConstants.pressureScale
    }

    public static func tilt(_ raw: Int16) -> Double {
        Double(max(raw, -Int16.max)) / PencilConstants.tiltScale
    }

    public static func rotationDegrees(_ raw: UInt16) -> Double {
        Double(raw) / PencilConstants.rotationSteps * PencilConstants.degreesPerTurn
    }

    private static func quantizedTilt(_ value: Double) -> Int16 {
        guard value.isFinite else { return 0 }
        return Int16((clamp(value, -1, 1) * PencilConstants.tiltScale).rounded())
    }

    private static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(max(value, lower), upper)
    }
}
