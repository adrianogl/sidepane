public struct MacMediaUsage: Sendable, Equatable {
    public var micApps: [String]
    public var otherMicApps: [DeviceApp]
    public var isBlackHoleDefaultInput: Bool
    public var defaultInputName: String
    public var outputApps: [String]
    public var otherOutputApps: [DeviceApp]

    public static let idle = MacMediaUsage(micApps: [], otherMicApps: [], isBlackHoleDefaultInput: false, defaultInputName: "", outputApps: [], otherOutputApps: [])

    public init(
        micApps: [String],
        otherMicApps: [DeviceApp],
        isBlackHoleDefaultInput: Bool,
        defaultInputName: String,
        outputApps: [String],
        otherOutputApps: [DeviceApp]
    ) {
        self.micApps = micApps
        self.otherMicApps = otherMicApps
        self.isBlackHoleDefaultInput = isBlackHoleDefaultInput
        self.defaultInputName = defaultInputName
        self.outputApps = outputApps
        self.otherOutputApps = otherOutputApps
    }
}
