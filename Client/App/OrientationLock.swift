import SidePaneKit
import UIKit

final class OrientationLock: NSObject, UIApplicationDelegate {
    static var locksLandscape: Bool { UserDefaults.standard.bool(forKey: AppConstants.locksLandscapeKey) }
    @MainActor private static var allowsPhonePortrait = false

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if ClientDevice.current.isPhone {
            return Self.allowsPhonePortrait ? .allButUpsideDown : .landscape
        }
        return Self.locksLandscape ? .landscape : .all
    }

    @MainActor
    static func setAllowsPhonePortrait(_ allows: Bool) {
        guard allows != allowsPhonePortrait else { return }
        allowsPhonePortrait = allows
        for scene in windowScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            guard !allows else { continue }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) { error in
                NSLog("SidePane: landscape geometry update failed: %@", String(describing: error))
            }
        }
    }

    @MainActor
    static func apply() {
        for scene in windowScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            guard locksLandscape else { continue }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) { error in
                NSLog("SidePane: landscape lock geometry update failed: %@", String(describing: error))
            }
        }
    }

    @MainActor
    static func interfaceOrientation() -> DisplayOrientation {
        guard let bounds = windowScenes.first?.coordinateSpace.bounds, bounds.width > 0, bounds.height > 0 else { return .landscape }
        return DisplayOrientation(width: Double(bounds.width), height: Double(bounds.height))
    }

    @MainActor
    private static var windowScenes: [UIWindowScene] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    }
}
