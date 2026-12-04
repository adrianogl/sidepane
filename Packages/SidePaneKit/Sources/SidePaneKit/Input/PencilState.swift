public struct PencilState: Sendable, Equatable {
    public let pressure: UInt16
    public let tiltX: Int16
    public let tiltY: Int16
    public let rotation: UInt16
    public let flags: PencilFlags

    public init(pressure: UInt16, tiltX: Int16, tiltY: Int16, rotation: UInt16, flags: PencilFlags) {
        self.pressure = pressure
        self.tiltX = tiltX
        self.tiltY = tiltY
        self.rotation = rotation
        self.flags = flags
    }

    public static let idle = PencilState(pressure: 0, tiltX: 0, tiltY: 0, rotation: 0, flags: [])
}
