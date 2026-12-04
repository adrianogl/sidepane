import SidePaneKit

struct DisplayPanel: Hashable {
    let pixelWidth: UInt16
    let pixelHeight: UInt16

    init(_ display: ClientDisplay) {
        let landscape = display.panel
        pixelWidth = landscape.pixelWidth
        pixelHeight = landscape.pixelHeight
    }

    func modes(including display: ClientDisplay) -> [ClientDisplay] {
        let scales = VirtualDisplayConstants.panelScales.filter { scale in
            scale == VirtualDisplayConstants.hiDPIScale
                || (pixelWidth.isMultiple(of: UInt16(scale)) && pixelHeight.isMultiple(of: UInt16(scale)))
        }
        let landscapes = (scales.contains(display.scale) ? scales : scales + [display.scale]).map {
            ClientDisplay(pixelWidth: pixelWidth, pixelHeight: pixelHeight, scale: $0)
        }
        return landscapes.flatMap { [$0, $0.oriented(.portrait)] }.filter(\.isValid)
    }
}
