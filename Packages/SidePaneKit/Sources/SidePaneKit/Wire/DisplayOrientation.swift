public enum DisplayOrientation: Sendable, Equatable, Hashable {
    case landscape
    case portrait

    public init(width: Double, height: Double) {
        self = width >= height ? .landscape : .portrait
    }
}
