public enum ControlMessageError: Error, Equatable, Sendable {
    case truncated
    case unknownType(UInt8)
    case unknownInputKind(UInt8)
    case invalidPencilFlags(UInt8)
    case tooManyFragments(Int)
    case unknownByeReason(UInt8)
    case unknownSessionRole(UInt8)
    case unknownCameraStatus(UInt8)
    case unknownMicStatus(UInt8)
    case unknownMicOffReason(UInt8)
    case unknownClipboardKind(UInt8)
    case invalidClipboardLength(kind: ClipboardKind, length: UInt32)
    case invalidClipboardChunk(Int)
    case invalidUTF8
    case invalidTextLength(Int)
    case invalidBool(UInt8)
    case invalidDisplay(width: UInt16, height: UInt16, scale: UInt8)
    case unknownQualityMode(UInt8)
    case unknownHostSettingKind(UInt8)
    case unknownMacSettingsPane(UInt8)
    case unknownMemoryPressure(UInt8)
    case tooManyApps(Int)
    case appIconTooLarge(Int)
    case tooManyDeviceNames(Int)
    case trailingBytes
    case frameTooLarge(Int)
}
