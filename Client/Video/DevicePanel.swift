import Darwin
import SidePaneKit

enum DevicePanel {
    static let modelIdentifier: String = {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }()

    static let landscapePixels: VideoSize? = PanelConstants.landscapePixelsByModel[modelIdentifier]
}
