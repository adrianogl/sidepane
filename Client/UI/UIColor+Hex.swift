import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension UIColor {
    convenience init(_ themed: ThemedHex) {
        self.init { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? themed.dark : themed.light)
        }
    }
}
