extension ClientDisplay {
    public func keepingTop(fraction: Double) -> ClientDisplay {
        guard fraction > 0, fraction < 1 else { return self }
        let step = Int(scale) % 2 == 0 ? Int(scale) : Int(scale) * 2
        let lowest = Int(ControlConstants.displayDimensionRange.lowerBound)
        let target = Int((Double(pixelHeight) * fraction + 0.001).rounded(.down)) / step * step
        let height = max(target, (lowest + step - 1) / step * step)
        guard height < Int(pixelHeight) else { return self }
        return ClientDisplay(pixelWidth: pixelWidth, pixelHeight: UInt16(height), scale: scale)
    }
}
