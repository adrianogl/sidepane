import UIKit

struct ClientDevice {
    @MainActor static let current = ClientDevice(
        isPhone: UIDevice.current.userInterfaceIdiom == .phone,
        nativeScale: UInt8(UIScreen.main.nativeScale.rounded())
    )

    let isPhone: Bool
    let supportsMoreSpace: Bool

    init(isPhone: Bool, nativeScale: UInt8) {
        self.isPhone = isPhone
        supportsMoreSpace = nativeScale >= AppConstants.moreSpaceMinimumNativeScale
    }

    var name: String { isPhone ? AppConstants.phoneName : AppConstants.padName }
}
