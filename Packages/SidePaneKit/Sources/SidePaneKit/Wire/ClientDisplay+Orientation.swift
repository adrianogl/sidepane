extension ClientDisplay {
    public var orientation: DisplayOrientation {
        DisplayOrientation(width: Double(pixelWidth), height: Double(pixelHeight))
    }

    public var panel: ClientDisplay {
        oriented(.landscape)
    }

    public func oriented(_ target: DisplayOrientation) -> ClientDisplay {
        guard orientation != target else { return self }
        return ClientDisplay(pixelWidth: pixelHeight, pixelHeight: pixelWidth, scale: scale)
    }
}
