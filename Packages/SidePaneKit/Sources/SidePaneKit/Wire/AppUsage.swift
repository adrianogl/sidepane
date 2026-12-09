public struct AppUsage: Sendable, Equatable, Identifiable {
    public var pid: Int32
    public var name: String
    public var cpuPercent: Float
    public var memoryBytes: UInt64

    public var id: Int32 { pid }

    public init(pid: Int32, name: String, cpuPercent: Float, memoryBytes: UInt64) {
        self.pid = pid
        self.name = name
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
    }
}
