import Foundation
import SidePaneKit
import UniformTypeIdentifiers

enum ClipboardConstants {
    static let handledChangeCountKey = "clipboardHandledChangeCount"
    static let textType = UTType.utf8PlainText.identifier
    static let pngType = UTType.png.identifier
    static let jpegType = UTType.jpeg.identifier
    static let localChunkInterval = DispatchTimeInterval.milliseconds(Int(SidePaneKit.ClipboardConstants.localChunkInterval / .milliseconds(1)))
    static let tailscaleChunkInterval = DispatchTimeInterval.milliseconds(Int(SidePaneKit.ClipboardConstants.tailscaleChunkInterval / .milliseconds(1)))
}
