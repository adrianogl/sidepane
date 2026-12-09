import AppKit

struct AppCPUSample {
    let app: NSRunningApplication
    let cpuNanoseconds: UInt64
    let memoryBytes: UInt64
}
