import AVFoundation
import Foundation
import QuartzCore

struct Mode {
    let format:AVCaptureDevice.Format
    let duration:CMTime
    var dimensions:CMVideoDimensions { CMVideoFormatDescriptionGetDimensions(format.formatDescription) }
    var fps:Double { 1/duration.seconds }
    var subtype:String {
        var code = CMFormatDescriptionGetMediaSubType(format.formatDescription).bigEndian
        return withUnsafeBytes(of:&code) {String(decoding:$0,as:UTF8.self)}
    }
    var name:String {
        String(format:"%d × %d  ·  %.2f FPS",locale:Locale(identifier:"en_US_POSIX"),dimensions.width,dimensions.height,fps)+"  "+subtype
    }
    func matches(_ other:Mode) -> Bool {
        dimensions.width == other.dimensions.width && dimensions.height == other.dimensions.height &&
        subtype == other.subtype && abs(fps-other.fps) < 0.15
    }
    var preferred:Bool { dimensions.width == 1280 && dimensions.height == 720 && abs(fps-60) < 0.2 }
}

final class Capture:NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private var session = AVCaptureSession()
    private let control = DispatchQueue(label:"CaptureView.setup",qos:.userInitiated)
    private let frames = DispatchQueue(label:"CaptureView.frames",qos:.userInteractive)
    private let comparison = FrameComparison()
    private var card:AVCaptureDevice?
    private var prev = Double.nan
    private var sample = Sample()
    private var latest:(CVPixelBuffer,Double)?
    private var lastPresented = 0.0, lastSource = 0.0, lastCombined = 0.0
    private var compareFrames = false
    private var out = AVCaptureVideoDataOutput()
    private var wantsNV12 = true
    func analyze(_ enabled:Bool) {
        frames.async {self.comparison.reset();self.compareFrames = enabled}
    }
    private func selectPixels() {
        let nv = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        let format = wantsNV12 && out.availableVideoPixelFormatTypes.contains(nv) ? nv : kCVPixelFormatType_32BGRA
        out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:format]
    }
    private let lock = NSLock()
    private var epoch = 0
    var draw:(()->Void)?
    var state:((String,Int,Bool)->Void)?
    var error:((String)->Void)?
    private var ticket = 0
    private var revision = 0
    private var sessionRevision = 0
    var presentationTime:(time:Double,source:Double) {
        lock.lock();defer {lock.unlock()}
        return (lastPresented,lastSource)
    }
    var hasFrame:Bool {
        lock.lock(); defer {lock.unlock()}
        return latest != nil
    }
    var newestArrival:Double? {
        lock.lock(); defer {lock.unlock()}
        return latest?.1
    }
    private func cleanSession() {
        ticket += 1
        out.setSampleBufferDelegate(nil,queue:nil)
        if session.isRunning {session.stopRunning()}
        for output in session.outputs {session.removeOutput(output)}
        for input in session.inputs {session.removeInput(input)}
        card = nil
        frames.sync {
            self.comparison.reset(); self.prev = .nan
            self.lock.lock(); self.sample = Sample(); self.epoch += 1; self.latest = nil;self.lastCombined = 0;self.lastPresented = 0; self.lock.unlock()
        }
        session = AVCaptureSession()
        out = AVCaptureVideoDataOutput()
    }
    func disconnect() {
        revision += 1
        control.async {self.cleanSession()}
    }
    func prepare(ready:@escaping ([Mode])->Void) {
        revision += 1
        let rev = revision
        control.async {
            self.cleanSession()
            self.sessionRevision = rev
            let cards = AVCaptureDevice.DiscoverySession(deviceTypes:[.external],mediaType:.video,position:.unspecified).devices
            guard let d = cards.first(where:{$0.localizedName.localizedCaseInsensitiveContains("USB Video")}),
                  let input = try? AVCaptureDeviceInput(device:d),self.session.canAddInput(input) else {
                self.fail(L("Connect a USB Video card or close other preview apps, then click Refresh.")); return
            }
            self.card = d
            self.session.addInput(input)
            let out = self.out
            guard self.session.canAddOutput(out) else { self.fail(L("Could not receive video."));return }
            self.session.addOutput(out)
            out.alwaysDiscardsLateVideoFrames = true
            self.selectPixels()
            out.setSampleBufferDelegate(self,queue:self.frames)
            var seen = Set<String>(), choices = [Mode]()
            for f in d.formats where CMVideoFormatDescriptionGetDimensions(f.formatDescription).width >= 1280 {
                for r in f.videoSupportedFrameRateRanges where r.maxFrameRate >= 29 {
                    let mode = Mode(format:f,duration:r.minFrameDuration)
                    if seen.insert(mode.name).inserted {choices.append(mode)}
                }
            }
            guard !choices.isEmpty else {self.fail(L("No HD input modes are available."));return}
            let list = choices
            DispatchQueue.main.async {if rev == self.revision {ready(list)}}
        }
    }
    private func fail(_ message:String) {
        let rev = sessionRevision
        DispatchQueue.main.async {if rev == self.revision {self.error?(message)}}
    }
    func start(_ mode:Mode, nv12:Bool) {
        control.async {
            if self.wantsNV12 != nv12 {
                self.session.stopRunning()
                self.wantsNV12 = nv12
                self.selectPixels()
            }
            self.ticket += 1
            self.configure(mode, ticket:self.ticket, attempt:1)
        }
    }
    private func configure(_ mode:Mode,ticket id:Int,attempt:Int) {
        guard id == ticket,let d = card else {return}
        do {
            // Start the graph before asking the UVC camera to switch. A session
            // preset committed after a device change may replace that change.
            if attempt == 2 {
                // Same stop → set → start path used successfully in CaptureView 2.
                session.stopRunning()
            } else {
                if attempt == 3 {
                    let preset: AVCaptureSession.Preset? = mode.dimensions.width == 1280 && mode.dimensions.height == 720 ? .hd1280x720 :
                        (mode.dimensions.width == 1920 && mode.dimensions.height == 1080 ? .hd1920x1080 : nil)
                    if let preset, session.canSetSessionPreset(preset) { session.sessionPreset = preset }
                }
                if !session.isRunning {session.startRunning()}
            }
            try d.lockForConfiguration()
            d.activeFormat = mode.format
            d.activeVideoMinFrameDuration = mode.duration
            d.activeVideoMaxFrameDuration = mode.duration
            d.unlockForConfiguration()
            if !session.isRunning {session.startRunning()}
            guard session.isRunning else {fail(L("Could not start the capture card. Select the input mode again."));return}
        } catch { fail(error.localizedDescription);return }
        frames.sync {
            self.comparison.reset(); self.prev = .nan
            self.lock.lock(); self.sample = Sample(); self.lastCombined = 0;self.lastPresented = 0; self.epoch += 1; self.latest = nil; self.lock.unlock()
        }
        // Some UVC devices renegotiate on first start. Check the live stream, not just the requested preset.
        control.asyncAfter(deadline:.now()+1.1) {
            guard id == self.ticket else {return}
            let active = Mode(format:d.activeFormat,duration:d.activeVideoMinFrameDuration)
            self.lock.lock()
            let size = (self.sample.width,self.sample.height)
            let cadence = self.sample.meanMS
            self.lock.unlock()
            let rateOK = !mode.preferred || (cadence > 0 && cadence < 19)
            let ok = rateOK && mode.matches(active) && size.0 == mode.dimensions.width && size.1 == mode.dimensions.height
            if !ok && attempt < 3 {
                if attempt == 2 && self.wantsNV12 && size.0 == 0 {
                    self.session.stopRunning();self.wantsNV12 = false;self.selectPixels()
                }
                self.configure(mode,ticket:id,attempt:attempt+1);return
            }
            let label = active.name
            let rev = self.sessionRevision
            DispatchQueue.main.async {if rev == self.revision {self.state?(label,attempt,ok)}}
        }
    }
    func captureOutput(_ output:AVCaptureOutput,didDrop sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection) {
        lock.lock(); sample.drops += 1; lock.unlock()
    }
    func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection) {
        let receivedAt = CACurrentMediaTime()
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else {return}
        let now = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        let diff = compareFrames ? comparison.compare(frame) : .first
        lock.lock()
        sample.record(diff,gap:now-prev)
        prev = now
        sample.pixel = CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ? "NV12" : "BGRA"
        sample.width = CVPixelBufferGetWidth(frame); sample.height = CVPixelBufferGetHeight(frame)
        let schedule = latest == nil
        if !schedule {sample.skipped += 1}
        latest = (frame,receivedAt)
        lock.unlock()
        if schedule {DispatchQueue.main.async {self.draw?()}}
    }
    func take() -> ((CVPixelBuffer,Double)?,Int) {
        lock.lock(); defer {lock.unlock()}
        let frame = latest; latest = nil
        return (frame,epoch)
    }
    func timing(_ generation:Int,arrival:Double,before:Double,acquired:Double,commit:Double) {
        lock.lock(); defer {lock.unlock()}
        guard generation == epoch,commit >= acquired,acquired >= before else {return}
        sample.drawable.append((acquired-before)*1000)
        sample.delivery.append(max(0,(acquired-arrival)*1000))
        sample.encoding.append((commit-acquired)*1000)
    }
    func shown(_ generation:Int, received:Double, at time:Double, committed:Double? = nil,synthetic:Bool = false) {
        lock.lock(); defer {lock.unlock()}
        guard epoch == generation else {return}
        if !time.isFinite || time <= 0 {sample.missingPresentation += 1;return}
        if lastCombined > 0 && time > lastCombined {sample.combinedIntervals.append((time-lastCombined)*1000)}
        lastCombined = max(time,lastCombined)
        if synthetic {sample.generated += 1;return}
        sample.presented += 1
        if let commit = committed, time >= commit {sample.submitted.append((time-commit)*1000)}
        if time >= received {sample.latency.append((time-received)*1000)}
        if lastPresented > 0 && time > lastPresented {sample.intervals.append((time-lastPresented)*1000)}
        if time > lastPresented {lastPresented = time;lastSource = received}
    }
    func finished(_ generation:Int, gpuMS:Double, success:Bool,synthetic:Bool = false) {
        lock.lock();defer {lock.unlock()}
        guard epoch == generation else {return}
        if !success {sample.commandErrors += 1}
        else if synthetic && gpuMS > 0 {sample.generationGPU.append(gpuMS)}
        else if gpuMS > 0 {sample.gpu.append(gpuMS)}
    }
    func busy(_ generation:Int) {
        lock.lock();defer {lock.unlock()}
        if epoch == generation {sample.busy += 1}
    }
    func report() -> Sample {
        lock.lock(); defer {lock.unlock()}
        let result = sample
        sample = Sample()
        return result
    }
}
