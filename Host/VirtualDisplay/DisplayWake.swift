import Foundation
import IOKit.pwr_mgt

final class DisplayWake {
    private var sleepAssertion: IOPMAssertionID = 0
    private var activityAssertion: IOPMAssertionID = 0

    func wake() {
        let reason = VirtualDisplayConstants.displayWakeReason as CFString
        let woke = IOPMAssertionDeclareUserActivity(reason, kIOPMUserActiveLocal, &activityAssertion)
        NSLog("SidePane: wake displays result=%d", woke)
    }

    func hold() {
        wake()
        let reason = VirtualDisplayConstants.displayWakeReason as CFString
        guard sleepAssertion == 0 else { return }
        let held = IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &sleepAssertion)
        if held != kIOReturnSuccess {
            sleepAssertion = 0
        }
    }

    func release() {
        guard sleepAssertion != 0 else { return }
        IOPMAssertionRelease(sleepAssertion)
        sleepAssertion = 0
    }
}
