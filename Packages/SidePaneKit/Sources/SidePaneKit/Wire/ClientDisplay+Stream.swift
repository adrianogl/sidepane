extension ClientDisplay {
    public var pointWidth: UInt16 { pixelWidth / UInt16(max(scale, 1)) }
    public var pointHeight: UInt16 { pixelHeight / UInt16(max(scale, 1)) }

    public var streamWidth: UInt16 { scale >= 2 ? pointWidth * 2 : pixelWidth }
    public var streamHeight: UInt16 { scale >= 2 ? pointHeight * 2 : pixelHeight }

    public func streams(width: UInt16, height: UInt16) -> Bool {
        streamWidth == width && streamHeight == height
    }

    public func resolving(streamWidth width: UInt16, streamHeight height: UInt16) -> ClientDisplay {
        let landscape = panel
        let variants = ControlConstants.preferredDisplayScales.flatMap { scale in
            let display = ClientDisplay(pixelWidth: landscape.pixelWidth, pixelHeight: landscape.pixelHeight, scale: scale)
            return [display, display.oriented(.portrait)]
        }
        let candidates = [self, oriented(.portrait), oriented(.landscape)] + variants
        return candidates.first { $0.isValid && $0.streams(width: width, height: height) }
            ?? ClientDisplay(pixelWidth: width, pixelHeight: height, scale: scale)
    }
}
