public enum HostSettingChange: Sendable, Equatable {
    case silencesDisplays(Bool)
    case sharesClipboard(Bool)
    case quality(VideoQualityMode)
}
