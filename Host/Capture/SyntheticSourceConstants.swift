import CoreGraphics
import CoreVideo

enum SyntheticSourceConstants {
    static let pixelFormat = kCVPixelFormatType_32BGRA
    static let minimumBufferCount = 4
    static let nanosecondsPerSecond = 1_000_000_000
    static let frameInterval = frameInterval(forFrameRate: EncoderConstants.frameRate)
    static let timerLeeway = DispatchTimeInterval.microseconds(200)
    static func frameInterval(forFrameRate frameRate: Int32) -> DispatchTimeInterval {
        .nanoseconds(nanosecondsPerSecond / Int(frameRate))
    }
    static let measuredFrameCount: UInt64 = 120
    static let backgroundColor = CGColor(srgbRed: 0.086, green: 0.094, blue: 0.11, alpha: 1)
    static let textColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    static let accentColor = CGColor(srgbRed: 0.435, green: 0.714, blue: 1, alpha: 1)
    static let fontName = "Menlo-Bold" as CFString
    static let clockFontSize: CGFloat = 400
    static let counterFontSize: CGFloat = 140
    static let clockY: CGFloat = 1100
    static let clockHeight: CGFloat = 520
    static let counterY: CGFloat = 760
    static let counterHeight: CGFloat = 220
    static let barY: CGFloat = 260
    static let barHeight: CGFloat = 320
    static let barWidth: CGFloat = 160
    static let textInset: CGFloat = 120
    static let sweepFrames: UInt64 = 60
}
