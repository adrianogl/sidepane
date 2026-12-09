import CoreAudio

struct AudioInputProcess {
    let pid: Int32
    let bundleID: String
    let inputDevices: [AudioObjectID]
}
