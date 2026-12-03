import AppKit
import Foundation
import SidePaneKit

struct MachineDetails {
    let modelName: String?
    let tailscaleName: String?
    let artwork: Data

    static let empty = MachineDetails(modelName: nil, tailscaleName: nil, artwork: Data())

    static func load() -> MachineDetails {
        MachineDetails(modelName: loadModelName(), tailscaleName: loadTailscaleName(), artwork: renderArtwork())
    }

    private static func loadModelName() -> String? {
        guard let output = run(NetworkConstants.systemProfilerPath, arguments: NetworkConstants.systemProfilerArguments),
              let report = try? JSONDecoder().decode(HardwareReport.self, from: output) else { return nil }
        return report.hardware.first?.machineName
    }

    private static func loadTailscaleName() -> String? {
        let fileManager = FileManager.default
        guard let path = NetworkConstants.tailscalePaths.first(where: fileManager.isExecutableFile(atPath:)),
              let output = run(path, arguments: NetworkConstants.tailscaleStatusArguments),
              let status = try? JSONDecoder().decode(TailscaleStatus.self, from: output) else { return nil }
        let name = status.node.dnsName.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return name.isEmpty ? nil : name
    }

    private static func run(_ path: String, arguments: [String]) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            NSLog("SidePane: %@ failed: %@", path, String(describing: error))
            return nil
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + NetworkConstants.processTimeout) {
            guard process.isRunning else { return }
            NSLog("SidePane: %@ timed out", path)
            process.terminate()
        }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? output : nil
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
