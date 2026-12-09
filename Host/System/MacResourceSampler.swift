import Darwin
import Foundation
import SidePaneKit

final class MacResourceSampler {
    private var lastTicks: (busy: UInt64, total: UInt64)?

    func cpuPercent() -> Float {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let user = UInt64(info.cpu_ticks.0), system = UInt64(info.cpu_ticks.1), idle = UInt64(info.cpu_ticks.2), nice = UInt64(info.cpu_ticks.3)
        let busy = user + system + nice
        let total = busy + idle
        defer { lastTicks = (busy, total) }
        guard let lastTicks, total > lastTicks.total, busy >= lastTicks.busy else { return 0 }
        return Float(Double(busy - lastTicks.busy) / Double(total - lastTicks.total) * 100)
    }

    func memoryUsedBytes() -> UInt64 {
        var info = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let pages = UInt64(info.internal_page_count) - min(UInt64(info.purgeable_count), UInt64(info.internal_page_count))
            + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return pages * UInt64(vm_kernel_page_size)
    }

    var memoryTotalBytes: UInt64 { ProcessInfo.processInfo.physicalMemory }

    func memoryPressure() -> MacMemoryPressure {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(SystemConstants.memoryPressureSysctl, &level, &size, nil, 0) == 0 else { return .normal }
        switch level {
        case SystemConstants.memoryPressureCriticalLevel...: return .critical
        case SystemConstants.memoryPressureWarningLevel...: return .warning
        default: return .normal
        }
    }
}
