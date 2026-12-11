import CoreGraphics

struct LayoutKeyStroke: Equatable {
    let keyCode: CGKeyCode
    let flags: CGEventFlags

    var modifierCount: Int {
        [CGEventFlags.maskShift, .maskAlternate].filter(flags.contains).count
    }
}
