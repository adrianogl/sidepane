import SwiftUI

enum ConnectionHealth {
    case good
    case warning
    case critical

    var color: Color {
        switch self {
        case .good: Color(uiColor: UIColor(hex: ConnectionHealthConstants.goodHex))
        case .warning: Color(uiColor: UIColor(hex: ConnectionHealthConstants.warningHex))
        case .critical: Color(uiColor: UIColor(hex: ConnectionHealthConstants.criticalHex))
        }
    }

    static func frameRate(_ framesPerSecond: Double) -> ConnectionHealth {
        if framesPerSecond >= ConnectionHealthConstants.goodFrameRate { return .good }
        return framesPerSecond >= ConnectionHealthConstants.criticalFrameRate ? .warning : .critical
    }

    static func latency(milliseconds: Double) -> ConnectionHealth {
        if milliseconds <= ConnectionHealthConstants.goodLatencyMilliseconds { return .good }
        return milliseconds <= ConnectionHealthConstants.warningLatencyMilliseconds ? .warning : .critical
    }

    static func loss(percent: Double) -> ConnectionHealth {
        if percent <= ConnectionHealthConstants.goodLossPercent { return .good }
        return percent <= ConnectionHealthConstants.warningLossPercent ? .warning : .critical
    }
}
