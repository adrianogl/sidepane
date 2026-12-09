import CoreAudio

struct AudioProcess {
    let pid: Int32
    let bundleID: String
    let devices: [AudioObjectID]
}
