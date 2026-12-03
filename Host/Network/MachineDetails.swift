import AppKit
import Foundation
import SidePaneKit

struct MachineDetails {
    let modelName: String?
    let artwork: Data

    static let empty = MachineDetails(modelName: nil, artwork: Data())

    static func load() -> MachineDetails {
        MachineDetails(modelName: loadModelName(), artwork: renderArtwork())
    }

    private static func loadModelName() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: NetworkConstants.systemProfilerPath)
        process.arguments = NetworkConstants.systemProfilerArguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            NSLog("SidePane: system_profiler failed: %@", String(describing: error))
            return nil
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + NetworkConstants.systemProfilerTimeout) {
            guard process.isRunning else { return }
            NSLog("SidePane: system_profiler timed out")
            process.terminate()
        }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let report = try? JSONDecoder().decode(HardwareReport.self, from: output) else { return nil }
        return report.hardware.first?.machineName
    }

    private static func renderArtwork() -> Data {
        guard let image = NSImage(named: NSImage.computerName) else { return Data() }
        for side in NetworkConstants.artworkSides {
            guard let png = png(of: image, side: side) else { continue }
            if png.count <= SidePaneConstants.maxArtworkByteCount { return png }
        }
        return Data()
    }

    private static func png(of image: NSImage, side: Int) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: side,
            pixelsHigh: side,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        return rep.representation(using: .png, properties: [:])
    }
}
