import Foundation
import IOKit.pwr_mgt

// Owned only by the main thread. The OS also clears the assertion on process exit.
final class ScreenAwake {
    private var assertion:IOPMAssertionID?
    private let acquire:()->IOPMAssertionID?
    private let release:(IOPMAssertionID)->Void
    private(set) var failed = false
    var active:Bool {assertion != nil}
    init(acquire:@escaping ()->IOPMAssertionID? = ScreenAwake.acquireSystem,
         release:@escaping (IOPMAssertionID)->Void = { _ = IOPMAssertionRelease($0) }) {
        self.acquire = acquire;self.release = release
    }
    static func acquireSystem() -> IOPMAssertionID? {
        var id = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),L("CaptureView — USB Video preview") as CFString,&id)
        return result == kIOReturnSuccess ? id : nil
    }
    func update(enabled:Bool, visible:Bool, streaming:Bool) {
        guard enabled && visible && streaming else {end();return}
        if assertion == nil {assertion = acquire();failed = assertion == nil}
    }
    func end() {
        if let id = assertion {release(id);assertion = nil}
        failed = false
    }
    deinit {end()}
}
