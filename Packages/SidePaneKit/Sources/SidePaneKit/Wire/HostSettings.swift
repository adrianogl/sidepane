public struct HostSettings: Sendable, Equatable {
    public var silencesDisplays: Bool
    public var sharesClipboard: Bool
    public var quality: VideoQualityMode
    public var isAirDropOn: Bool
    public var isUniversalControlOn: Bool
    public var otherDeviceNames: [String]

    public init(
        silencesDisplays: Bool,
        sharesClipboard: Bool,
        quality: VideoQualityMode,
        isAirDropOn: Bool,
        isUniversalControlOn: Bool,
        otherDeviceNames: [String]
    ) {
        self.silencesDisplays = silencesDisplays
        self.sharesClipboard = sharesClipboard
        self.quality = quality
        self.isAirDropOn = isAirDropOn
        self.isUniversalControlOn = isUniversalControlOn
        self.otherDeviceNames = otherDeviceNames
    }
}
