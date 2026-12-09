import Foundation

enum PerformanceFormat {
    static func milliseconds(_ nanoseconds: UInt64) -> Double {
        Double(nanoseconds) / UIConstants.nanosecondsPerMillisecond
    }

    static func milliseconds(micros: UInt32) -> Double {
        Double(micros) / PerformanceUIConstants.microsecondsPerMillisecond
    }

    static func duration(_ milliseconds: Double?) -> String {
        guard let milliseconds else { return PerformanceUIConstants.missingValue }
        return "\(Int(milliseconds.rounded())) ms"
    }

    static func percent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(value < 10 ? 1 : 0))) + "%"
    }

    static func rate(_ value: Double) -> String {
        "\(Int(value.rounded()))/s"
    }

    static func wholePercent(_ value: Float) -> String {
        guard value.isFinite else { return PerformanceUIConstants.missingValue }
        return "\(Int(min(max(value, 0), 999).rounded()))%"
    }
}
