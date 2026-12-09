public struct MacMediaUsage: Sendable, Equatable {
    public var micApps: [String]
    public var otherMicApps: [OtherMicApp]
    public var isBlackHoleDefaultInput: Bool
    public var defaultInputName: String

    public static let idle = MacMediaUsage(micApps: [], otherMicApps: [], isBlackHoleDefaultInput: false, defaultInputName: "")

    public init(micApps: [String], otherMicApps: [OtherMicApp], isBlackHoleDefaultInput: Bool, defaultInputName: String) {
        self.micApps = micApps
        self.otherMicApps = otherMicApps
        self.isBlackHoleDefaultInput = isBlackHoleDefaultInput
        self.defaultInputName = defaultInputName
    }
}
