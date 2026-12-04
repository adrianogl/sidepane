import AppKit
import SidePaneKit
import UniformTypeIdentifiers

enum MacPasteboard {
    static var changeCount: Int { NSPasteboard.general.changeCount }

    static func read() -> PasteboardReadResult {
        let pasteboard = NSPasteboard.general
        let types = pasteboard.types ?? []
        if types.contains(where: ClipboardConstants.privacyTypes.contains) {
            return .concealed
        }
        if types.contains(.fileURL) {
            return .unsupported
        }
        if types.contains(.string) {
            guard let text = pasteboard.string(forType: .string), !text.isEmpty else { return .unsupported }
            let data = Data(text.utf8)
            guard data.count <= ClipboardKind.text.maxByteCount else { return .tooLarge(.text) }
            return .item(ClipboardItem(kind: .text, data: data))
        }
        if let png = pasteboard.data(forType: .png), !png.isEmpty {
            guard png.count <= ClipboardKind.png.maxByteCount else { return .image(png) }
            return .item(ClipboardItem(kind: .png, data: png))
        }
        if let jpeg = pasteboard.data(forType: ClipboardConstants.jpegType), !jpeg.isEmpty {
            guard jpeg.count <= ClipboardKind.jpeg.maxByteCount else { return .tooLarge(.jpeg) }
            return .item(ClipboardItem(kind: .jpeg, data: jpeg))
        }
        guard let imageType = types.first(where: { UTType($0.rawValue)?.conforms(to: .image) == true }),
              let data = pasteboard.data(forType: imageType), !data.isEmpty
        else { return .unsupported }
        return .image(data)
    }

    static func encodeImage(_ data: Data) -> PasteboardReadResult {
        guard let bitmap = NSBitmapImageRep(data: data) else { return .unsupported }
        if !data.starts(with: ClipboardConstants.pngSignature),
           let png = bitmap.representation(using: .png, properties: [:]),
           !png.isEmpty, png.count <= ClipboardKind.png.maxByteCount {
            return .item(ClipboardItem(kind: .png, data: png))
        }
        let properties: [NSBitmapImageRep.PropertyKey: Any] = [.compressionFactor: SidePaneKit.ClipboardConstants.jpegFallbackQuality]
        guard let jpeg = bitmap.representation(using: .jpeg, properties: properties),
              !jpeg.isEmpty, jpeg.count <= ClipboardKind.jpeg.maxByteCount
        else { return .tooLarge(.png) }
        return .item(ClipboardItem(kind: .jpeg, data: jpeg))
    }

    static func tiffData(for item: ClipboardItem) -> Data? {
        guard item.kind != .text else { return nil }
        return NSBitmapImageRep(data: item.data)?.tiffRepresentation
    }

    static func write(_ item: ClipboardItem, tiff: Data?) -> Int {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            pasteboard.setString(String(decoding: item.data, as: UTF8.self), forType: .string)
        case .png:
            pasteboard.setData(item.data, forType: .png)
        case .jpeg:
            pasteboard.setData(item.data, forType: ClipboardConstants.jpegType)
        }
        if let tiff {
            pasteboard.setData(tiff, forType: .tiff)
        }
        pasteboard.setString(Bundle.main.bundleIdentifier ?? "", forType: ClipboardConstants.sourceType)
        return pasteboard.changeCount
    }
}
