import SidePaneKit
import UIKit

extension ClientDisplay {
    @MainActor
    init(nativeOf screen: UIScreen, prefersMoreSpace: Bool) {
        let bounds = screen.nativeBounds
        let nativeScale = UInt8(screen.nativeScale.rounded())
        self.init(
            pixelWidth: UInt16(max(bounds.width, bounds.height)),
            pixelHeight: UInt16(min(bounds.width, bounds.height)),
            scale: prefersMoreSpace && ClientDevice.current.supportsMoreSpace ? AppConstants.moreSpaceScale : nativeScale
        )
    }
}
