import AVFoundation
import UIKit

final class VideoDisplayView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }

    var renderer: AVSampleBufferVideoRenderer { displayLayer.sampleBufferRenderer }

    private var displayLayer: AVSampleBufferDisplayLayer {
        guard let displayLayer = layer as? AVSampleBufferDisplayLayer else {
            preconditionFailure("VideoDisplayView requires an AVSampleBufferDisplayLayer")
        }
        return displayLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        displayLayer.videoGravity = .resizeAspect
    }

    required init?(coder: NSCoder) { nil }
}
