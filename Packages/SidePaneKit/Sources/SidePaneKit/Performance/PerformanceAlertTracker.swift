public struct PerformanceAlertTracker: Sendable {
    private let delay: UInt64
    private var pendingStage: PerformanceStage?
    private var pendingSince: UInt64 = 0
    private var clearSince: UInt64?
    public private(set) var alert: PerformanceAlert?

    public init(delayNanoseconds: UInt64 = PerformanceConstants.alertDelayNanoseconds) {
        delay = delayNanoseconds
    }

    @discardableResult
    public mutating func record(_ diagnosis: PerformanceDiagnosis, at now: UInt64) -> PerformanceAlert? {
        guard let culprit = diagnosis.culprit else {
            pendingStage = nil
            let since = clearSince ?? now
            clearSince = since
            if now &- since >= delay { alert = nil }
            return alert
        }
        clearSince = nil
        let current = PerformanceAlert(stage: culprit, level: diagnosis.level(of: culprit))
        if alert?.stage == culprit {
            pendingStage = nil
            alert = current
            return alert
        }
        if pendingStage != culprit {
            pendingStage = culprit
            pendingSince = now
        }
        if now &- pendingSince >= delay {
            alert = current
            pendingStage = nil
        }
        return alert
    }
}
