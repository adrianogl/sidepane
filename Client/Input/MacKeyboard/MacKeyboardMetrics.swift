import CoreGraphics

struct MacKeyboardMetrics {
    let scale: CGFloat
    let unit: CGFloat
    let keyGap: CGFloat
    let sidePadding: CGFloat
    let rowGap: CGFloat
    let numberRowHeight: CGFloat
    let letterRowHeight: CGFloat
    let stripHeight: CGFloat
    let bottomPadding: CGFloat

    var totalHeight: CGFloat {
        let rows = CGFloat(MacKeyboardConstants.letterRowCount)
        return stripHeight + numberRowHeight + rows * letterRowHeight + rows * rowGap + bottomPadding
    }

    init(width: CGFloat) {
        scale = width / MacKeyboardConstants.referenceWidth
        keyGap = MacKeyboardConstants.keyGap * scale
        sidePadding = MacKeyboardConstants.sidePadding * scale
        rowGap = MacKeyboardConstants.rowGap * scale
        unit = (width - 2 * sidePadding + keyGap) / MacKeyboardConstants.unitsPerRow
        numberRowHeight = MacKeyboardConstants.numberRowHeight * scale
        letterRowHeight = MacKeyboardConstants.letterRowHeight * scale
        stripHeight = MacKeyboardConstants.stripHeight * scale
        bottomPadding = MacKeyboardConstants.bottomPadding * scale
    }
}
