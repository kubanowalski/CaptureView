import AVFoundation
import Foundation

// Keep the audio graph separate so that switching picture modes cannot reset it.
final class CardAudio {
    let queue = DispatchQueue(label:"CaptureView.audio")
    private var session: AVCaptureSession?
    private var monitor: AVCaptureAudioPreviewOutput?
    static func matches(_ name: String) -> Bool {
        let n = name.lowercased()
        return ["usb digital audio","usb video","macrosilicon"].contains(where:{ n.contains($0) })
    }
    func volume(_ value:Float) {queue.async {self.monitor?.volume = value}}
    func stop() {
        queue.async {
            self.monitor?.volume = 0
            self.session?.stopRunning()
            self.session = nil; self.monitor = nil
        }
    }
    func start(volume:Float, done:@escaping (String?)->Void) {
        guard AVCaptureDevice.authorizationStatus(for:.audio) == .authorized else {
            done(L("Microphone access is required."));return
        }
        self.queue.async {
                self.monitor?.volume = 0
                self.session?.stopRunning()
                self.session = nil;self.monitor = nil
                let devices = AVCaptureDevice.DiscoverySession(deviceTypes:[.microphone],mediaType:.audio,position:.unspecified).devices
                let matches = devices.filter { Self.matches($0.localizedName) }
                let s = AVCaptureSession(), p = AVCaptureAudioPreviewOutput()
                guard matches.count == 1, let d = matches.first, let input = try? AVCaptureDeviceInput(device:d), s.canAddInput(input) else {
                    DispatchQueue.main.async {done(L("Could not identify a single USB Digital Audio input. Check the card connection."))}
                    return
                }
                s.addInput(input)
                guard s.canAddOutput(p) else {DispatchQueue.main.async {done(L("Could not start audio monitoring."))}; return}
                s.addOutput(p)
                p.volume = volume
                s.startRunning()
                let ok = s.isRunning
                if ok {self.session = s; self.monitor = p}
                DispatchQueue.main.async {done(ok ? nil : L("The capture card did not start its audio stream."))}
        }
    }
}
