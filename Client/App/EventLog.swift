import Foundation

enum EventLog {
    private static let lock = NSLock()

    static func write(_ line: String) {
        NSLog("SidePane: %@", line)
        lock.lock()
        defer { lock.unlock() }
        guard let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = directory.appendingPathComponent(AppConstants.eventLogFileName)
        let entry = Data("\(Date()) \(line)\n".utf8)
        guard let handle = try? FileHandle(forWritingTo: url) else {
            try? entry.write(to: url)
            return
        }
        handle.seekToEndOfFile()
        handle.write(entry)
        try? handle.close()
    }
}
