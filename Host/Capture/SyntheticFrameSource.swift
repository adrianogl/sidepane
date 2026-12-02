import CoreGraphics
import CoreText
import CoreVideo
import Foundation
import IOSurface

final class SyntheticFrameSource: VideoSource, @unchecked Sendable {
    let pixelWidth: Int
    let pixelHeight: Int
    private let queue = DispatchQueue(label: "dev.aglv.sidepane.synthetic", qos: .userInteractive)
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private let clockFont = CTFontCreateWithName(SyntheticSourceConstants.fontName, SyntheticSourceConstants.clockFontSize, nil)
    private let counterFont = CTFontCreateWithName(SyntheticSourceConstants.fontName, SyntheticSourceConstants.counterFontSize, nil)
    private let clockRect: CGRect
    private let counterRect: CGRect
    private let barBand: CGRect
    private var timer: DispatchSourceTimer?
    private var pool: CVPixelBufferPool?
    private var onFrame: (@Sendable (CVPixelBuffer, UInt64) -> Void)?
    private var preparedSurfaces = Set<IOSurfaceID>()
    private var frameCount: UInt64 = 0
    private var measuredDrawTotal: UInt64 = 0
    private var measuredDrawMax: UInt64 = 0

    init(pixelWidth: Int, pixelHeight: Int) {
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        let width = CGFloat(pixelWidth)
        clockRect = CGRect(x: 0, y: SyntheticSourceConstants.clockY, width: width, height: SyntheticSourceConstants.clockHeight)
        counterRect = CGRect(x: 0, y: SyntheticSourceConstants.counterY, width: width, height: SyntheticSourceConstants.counterHeight)
        barBand = CGRect(x: 0, y: SyntheticSourceConstants.barY, width: width, height: SyntheticSourceConstants.barHeight)
    }

    func start(onFrame: @escaping @Sendable (CVPixelBuffer, UInt64) -> Void) async throws {
        let pool = try makePool()
        queue.sync {
            guard timer == nil else { return }
            self.pool = pool
            self.onFrame = onFrame
            let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
            timer.schedule(deadline: .now(), repeating: SyntheticSourceConstants.frameInterval, leeway: SyntheticSourceConstants.timerLeeway)
            timer.setEventHandler { [weak self] in self?.renderFrame() }
            timer.resume()
            self.timer = timer
        }
    }

    func stop() async {
        queue.sync {
            timer?.cancel()
            timer = nil
            onFrame = nil
        }
    }

    func setFrameRate(_ frameRate: Int32) async {
        queue.sync {
            timer?.schedule(deadline: .now(), repeating: SyntheticSourceConstants.frameInterval(forFrameRate: frameRate), leeway: SyntheticSourceConstants.timerLeeway)
        }
    }

    private func makePool() throws -> CVPixelBufferPool {
        let bufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: SyntheticSourceConstants.pixelFormat,
            kCVPixelBufferWidthKey as String: pixelWidth,
            kCVPixelBufferHeightKey as String: pixelHeight,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let poolAttributes: [String: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey as String: SyntheticSourceConstants.minimumBufferCount
        ]
        var pool: CVPixelBufferPool?
        let status = CVPixelBufferPoolCreate(nil, poolAttributes as CFDictionary, bufferAttributes as CFDictionary, &pool)
        guard status == kCVReturnSuccess, let pool else { throw SyntheticSourceError.poolCreationFailed(status) }
        return pool
    }

    private func renderFrame() {
        guard let pool, let onFrame else { return }
        let startedAt = DispatchTime.now().uptimeNanoseconds
        var created: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &created) == kCVReturnSuccess, let buffer = created else { return }
        CVPixelBufferLockBaseAddress(buffer, [])
        if let context = makeContext(for: buffer) {
            prepareIfNeeded(buffer, context: context)
            draw(in: context, uptimeNanoseconds: startedAt)
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        recordDrawCost(DispatchTime.now().uptimeNanoseconds - startedAt)
        frameCount += 1
        onFrame(buffer, startedAt)
    }

    private func makeContext(for buffer: CVPixelBuffer) -> CGContext? {
        CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )
    }

    private func prepareIfNeeded(_ buffer: CVPixelBuffer, context: CGContext) {
        guard let surface = CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue() else {
            fill(context, CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
            return
        }
        let surfaceID = IOSurfaceGetID(surface)
        guard !preparedSurfaces.contains(surfaceID) else { return }
        preparedSurfaces.insert(surfaceID)
        fill(context, CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
    }

    private func draw(in context: CGContext, uptimeNanoseconds: UInt64) {
        fill(context, clockRect)
        fill(context, counterRect)
        fill(context, barBand)

        let milliseconds = uptimeNanoseconds / 1_000_000
        drawText("\(milliseconds) ms", font: clockFont, color: SyntheticSourceConstants.textColor, in: clockRect, context: context)
        drawText("frame \(frameCount)", font: counterFont, color: SyntheticSourceConstants.accentColor, in: counterRect, context: context)

        let band = barBand
        let travel = band.width - SyntheticSourceConstants.barWidth
        let progress = CGFloat(frameCount % SyntheticSourceConstants.sweepFrames) / CGFloat(SyntheticSourceConstants.sweepFrames - 1)
        context.setFillColor(SyntheticSourceConstants.accentColor)
        context.fill(CGRect(x: band.minX + travel * progress, y: band.minY, width: SyntheticSourceConstants.barWidth, height: band.height))
    }

    private func fill(_ context: CGContext, _ rect: CGRect) {
        context.setFillColor(SyntheticSourceConstants.backgroundColor)
        context.fill(rect)
    }

    private func drawText(_ text: String, font: CTFont, color: CGColor, in rect: CGRect, context: CGContext) {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let descent = CTFontGetDescent(font)
        context.textPosition = CGPoint(x: rect.minX + SyntheticSourceConstants.textInset, y: rect.minY + descent)
        CTLineDraw(line, context)
    }

    private func recordDrawCost(_ nanoseconds: UInt64) {
        guard frameCount < SyntheticSourceConstants.measuredFrameCount else { return }
        measuredDrawTotal += nanoseconds
        measuredDrawMax = max(measuredDrawMax, nanoseconds)
        guard frameCount == SyntheticSourceConstants.measuredFrameCount - 1 else { return }
        NSLog(
            "SidePane: synthetic draw avg_us=%llu max_us=%llu frames=%llu",
            measuredDrawTotal / SyntheticSourceConstants.measuredFrameCount / 1000,
            measuredDrawMax / 1000,
            SyntheticSourceConstants.measuredFrameCount
        )
    }
}
