import AppKit
import Darwin
import SidePaneKit

final class AppUsageSampler: @unchecked Sendable {
    private let queue = DispatchQueue(label: SystemConstants.appUsageQueueLabel, qos: .utility)
    private var isSampling = false
    private var iconCache: [Int32: Data] = [:]
    private let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()

    func sample(completion: @escaping ([AppUsage], [Int32: Data]) -> Void) {
        queue.async { [self] in
            guard !isSampling else { return }
            isSampling = true
            let first = cpuSamples()
            queue.asyncAfter(deadline: .now() + SystemConstants.appUsageSampleInterval) { [self] in
                let usage = usage(from: first, to: cpuSamples())
                isSampling = false
                completion(usage, iconCache.filter { pid, icon in !icon.isEmpty && usage.contains { $0.pid == pid } })
            }
        }
    }

    func quit(pid: Int32) {
        DispatchQueue.main.async {
            guard let app = NSRunningApplication(processIdentifier: pid) else { return }
            NSLog("SidePane: asking %@ to quit", app.localizedName ?? "\(pid)")
            app.terminate()
        }
    }

    private func cpuSamples() -> [Int32: AppCPUSample] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var samples: [Int32: AppCPUSample] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            let pid = app.processIdentifier
            guard pid != ownPID, !SystemConstants.excludedAppBundleIDs.contains(app.bundleIdentifier ?? ""),
                  let usage = resourceUsage(pid: pid) else { continue }
            samples[pid] = AppCPUSample(app: app, cpuNanoseconds: usage.cpuNanoseconds, memoryBytes: usage.memoryBytes)
        }
        return samples
    }

    private func usage(from first: [Int32: AppCPUSample], to second: [Int32: AppCPUSample]) -> [AppUsage] {
        let intervalNanoseconds = SystemConstants.appUsageSampleSeconds * 1_000_000_000
        let ranked = second.compactMap { pid, sample -> (AppCPUSample, Double)? in
            guard let previous = first[pid], sample.cpuNanoseconds >= previous.cpuNanoseconds else { return nil }
            return (sample, Double(sample.cpuNanoseconds - previous.cpuNanoseconds) / intervalNanoseconds * 100)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(ControlConstants.maxAppUsageCount)
        iconCache = iconCache.filter { second[$0.key] != nil }
        return ranked.map { sample, percent in
            cacheIcon(for: sample.app)
            let name = (sample.app.localizedName ?? sample.app.bundleIdentifier ?? "\(sample.app.processIdentifier)").trimmingCharacters(in: .controlCharacters)
            return AppUsage(
                pid: sample.app.processIdentifier,
                name: Self.truncated(name, maxBytes: ControlConstants.maxAppNameByteCount),
                cpuPercent: Float(percent),
                memoryBytes: sample.memoryBytes
            )
        }
    }

    private func resourceUsage(pid: Int32) -> (cpuNanoseconds: UInt64, memoryBytes: UInt64)? {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
        }
        guard result == 0 else { return nil }
        let ticks = info.ri_user_time + info.ri_system_time
        return (ticks * UInt64(timebase.numer) / UInt64(max(timebase.denom, 1)), info.ri_phys_footprint)
    }

    private func cacheIcon(for app: NSRunningApplication) {
        guard iconCache[app.processIdentifier] == nil else { return }
        guard let image = app.icon else {
            iconCache[app.processIdentifier] = Data()
            return
        }
        let data = SystemConstants.appIconSides.lazy
            .compactMap { Self.png(image, side: $0) }
            .first { $0.count <= ControlConstants.maxAppIconByteCount } ?? Data()
        iconCache[app.processIdentifier] = data
    }

    private static func truncated(_ name: String, maxBytes: Int) -> String {
        var scalars = String.UnicodeScalarView()
        var byteCount = 0
        for scalar in name.unicodeScalars {
            byteCount += String(scalar).utf8.count
            guard byteCount <= maxBytes else { break }
            scalars.append(scalar)
        }
        return String(scalars)
    }

    private static func png(_ image: NSImage, side: Int) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}
