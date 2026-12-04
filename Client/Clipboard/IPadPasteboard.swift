import SidePaneKit
import UIKit

enum IPadPasteboard {
    static var changeCount: Int { UIPasteboard.general.changeCount }

    static var hasContent: Bool {
        let pasteboard = UIPasteboard.general
        return pasteboard.hasStrings || pasteboard.hasImages
    }

    static func read() -> PasteboardReadResult {
        let pasteboard = UIPasteboard.general
        if pasteboard.hasStrings {
            guard let text = pasteboard.string, !text.isEmpty else { return .unavailable }
            let data = Data(text.utf8)
            guard data.count <= ClipboardKind.text.maxByteCount else { return .tooLarge(.text) }
            return .item(ClipboardItem(kind: .text, data: data))
        }
        if let png = pasteboard.data(forPasteboardType: ClipboardConstants.pngType), !png.isEmpty {
            return fitting(png, kind: .png)
        }
        if let jpeg = pasteboard.data(forPasteboardType: ClipboardConstants.jpegType), !jpeg.isEmpty {
            return fitting(jpeg, kind: .jpeg)
        }
        guard let png = pasteboard.image?.pngData(), !png.isEmpty else { return .unavailable }
        return fitting(png, kind: .png)
    }

    static func write(_ item: ClipboardItem) -> Int {
        let pasteboard = UIPasteboard.general
        let entry: [String: Any]
        switch item.kind {
        case .text:
            entry = [ClipboardConstants.textType: String(decoding: item.data, as: UTF8.self)]
        case .png:
            entry = [ClipboardConstants.pngType: item.data]
        case .jpeg:
            entry = [ClipboardConstants.jpegType: item.data]
        }
        pasteboard.setItems([entry], options: [.localOnly: true])
        return pasteboard.changeCount
    }

    private static func fitting(_ data: Data, kind: ClipboardKind) -> PasteboardReadResult {
        guard data.count > kind.maxByteCount else { return .item(ClipboardItem(kind: kind, data: data)) }
        guard kind == .png,
              let jpeg = UIImage(data: data)?.jpegData(compressionQuality: SidePaneKit.ClipboardConstants.jpegFallbackQuality),
              !jpeg.isEmpty, jpeg.count <= ClipboardKind.jpeg.maxByteCount
        else { return .tooLarge(kind) }
        return .item(ClipboardItem(kind: .jpeg, data: jpeg))
    }
}
