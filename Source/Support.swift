import AppKit
import AVFoundation

enum Consent:CaseIterable {
    case video, audio
    var media:AVMediaType {self == .video ? .video:.audio}
    var service:String {self == .video ? "Camera":"Microphone"}
    var title:String {self == .video ? L("Camera"):L("Microphone")}
    var status:AVAuthorizationStatus {AVCaptureDevice.authorizationStatus(for:media)}
    var label:String {
        switch status {
        case .authorized:return L("access granted")
        case .notDetermined:return L("request access")
        case .denied:return L("denied • ask again")
        default:return L("restricted by macOS")
        }
    }
    func resetArguments(status:AVAuthorizationStatus,bundle:String?) -> [String]? {
        guard status == .denied,let bundle,bundle == "com.kubanowalski.CaptureView" else {return nil}
        return ["reset",service,bundle]
    }
    func showSettings() {
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_"+service) {
            NSWorkspace.shared.open(url)
        }
    }
    // Called only by the explicit confirmation button for a previously denied service.
    func resetDeniedDecision(done:@escaping (Bool)->Void) {
        guard let args = resetArguments(status:status,bundle:Bundle.main.bundleIdentifier) else {done(false);return}
        DispatchQueue.global(qos:.userInitiated).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath:"/usr/bin/tccutil")
            proc.arguments = args
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            let ok:Bool
            do {try proc.run();proc.waitUntilExit();ok = proc.terminationStatus == 0}
            catch {ok = false}
            DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {done(ok)}
        }
    }
}

// Use measured PTS, not the advertised frame rate. A 30 Hz source may advertise 60 Hz.
struct Cadence {
    private(set) var active = false
    private var next = 0.0
    private var good = 0
    init(confirmed:Bool = false) {active = confirmed;good = confirmed ? 2:0}
    mutating func update(enabled:Bool,sync:Bool,mean:Double,frames:Int,refresh:Int) {
        guard enabled && sync && (59...61).contains(refresh) && frames >= 8 && (31...35.5).contains(mean) else {
            self = Cadence();return
        }
        good = min(2,good+1)
        if good == 2 {active = true}
    }
    mutating func due(target:Double,period:Double,age:Double?) -> Bool {
        guard active && target.isFinite && period > 0 else {return false}
        if next > 0 && target + period*0.35 < next {return false}
        guard let age else {next = 0;return false}
        // Pick a phase away from the USB delivery boundary, then keep the
        // same two-refresh interval. A missed slot must not cause a 1-tick catch-up.
        if next == 0 || target-next > period*0.65 {
            if age < 0.003 {next = 0;return false}
        }
        next = target + period*2
        return true
    }
}

struct Recovery {
    var empty = 0
    var attempts = 0
    mutating func shouldRetry(frames:Int,visible:Bool) -> Bool {
        if frames > 0 {empty = 0;attempts = 0;return false}
        guard visible else {empty = 0;return false}
        empty += 1
        guard empty >= 3 && attempts < 2 else {return false}
        empty = 0;attempts += 1
        return true
    }
}
