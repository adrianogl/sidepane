enum DeviceKind: Equatable {
    case iPad
    case iPhone

    init(deviceName: String) {
        self = deviceName.hasPrefix(NetworkConstants.iPhoneDeviceNamePrefix) ? .iPhone : .iPad
    }

    var displayName: String {
        switch self {
        case .iPad: "iPad"
        case .iPhone: "iPhone"
        }
    }
}
