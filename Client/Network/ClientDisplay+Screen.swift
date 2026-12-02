import SidePaneKit
import UIKit

extension ClientDisplay {
    @MainActor
    init(nativeOf screen: UIScreen) {
        let bounds = screen.nativeBounds
        self.init(
            pixelWidth: UInt16(max(bounds.width, bounds.height)),
            pixelHeight: UInt16(min(bounds.width, bounds.height)),
            scale: UInt8(screen.nativeScale.rounded())
        )
    }
}
