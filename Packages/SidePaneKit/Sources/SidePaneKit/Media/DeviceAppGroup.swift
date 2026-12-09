public struct DeviceAppGroup: Sendable, Equatable {
    public var device: String
    public var apps: [String]

    public init(device: String, apps: [String]) {
        self.device = device
        self.apps = apps
    }
}
