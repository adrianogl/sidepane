import CoreVideo
import Foundation
import VideoToolbox

final class CameraCropper {
    private var session: VTPixelTransferSession?
    private var pool: CVPixelBufferPool?
    private var poolWidth = 0
    private var poolHeight = 0

    deinit {
        if let session {
            VTPixelTransferSessionInvalidate(session)
        }
    }

    func landscape(_ pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard height > width else { return pixelBuffer }
        let croppedHeight = (width * CameraConstants.landscapeAspectHeight / CameraConstants.landscapeAspectWidth + 1) / 2 * 2
        guard let session = transferSession(), let pool = pool(width: width, height: croppedHeight) else { return nil }
        var output: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &output) == kCVReturnSuccess, let output else { return nil }
        let status = VTPixelTransferSessionTransferImage(session, from: pixelBuffer, to: output)
        guard status == noErr else {
            NSLog("SidePane: camera crop failed (%d)", status)
            return nil
        }
        return output
    }

    private func transferSession() -> VTPixelTransferSession? {
        if let session { return session }
        var created: VTPixelTransferSession?
        guard VTPixelTransferSessionCreate(allocator: kCFAllocatorDefault, pixelTransferSessionOut: &created) == noErr, let created else { return nil }
        VTSessionSetProperty(created, key: kVTPixelTransferPropertyKey_ScalingMode, value: kVTScalingMode_Trim)
        session = created
        return created
    }

    private func pool(width: Int, height: Int) -> CVPixelBufferPool? {
        if let pool, poolWidth == width, poolHeight == height { return pool }
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: CameraConstants.pixelFormat,
            kCVPixelBufferWidthKey: width,
            kCVPixelBufferHeightKey: height,
            kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any]()
        ]
        var created: CVPixelBufferPool?
        guard CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attributes as CFDictionary, &created) == kCVReturnSuccess, let created else { return nil }
        pool = created
        poolWidth = width
        poolHeight = height
        return created
    }
}
