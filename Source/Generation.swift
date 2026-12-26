import AppKit
import MetalKit

extension Preview {
    var canGenerate:Bool {
        measuring && usingSync && (59...61).contains(refreshHz) && rate.hz == 30
            && [3,4].contains(scaler.indexOfSelectedItem) && direct != nil && lastPixel == "NV12"
    }
    func endGeneration(_ message:String = "") {
        if benchmark && testingMotion {testFailure = message.isEmpty ? L("Frame generation interrupted.") : message}
        generate.state = .off
        if route.interpolates {stopPacing()}
        sequence = MotionSequence();slowMotion = 0
        motionNote = message;motionNoteUntil = CACurrentMediaTime()+6
        syncOptions()
        if !message.isEmpty {stats.stringValue = message;reveal()}
    }
    var canCompareRenderers:Bool {
        guard spatial.available,choices.indices.contains(modes.indexOfSelectedItem) else {return false}
        let d = choices[modes.indexOfSelectedItem].dimensions
        let source = CGRect(x:0,y:0,width:Int(d.width),height:Int(d.height))
        return FXSize(source,CGRect(origin:.zero,size:screen.drawableSize)) != nil
    }
    @objc func compareMotionRenderers() {
        if benchmark {finishTest(cancelled:true);return}
        guard canCompareRenderers else {
            let alert = NSAlert()
            alert.messageText = L("This comparison requires MetalFX and an enlarged preview.")
            alert.informativeText = L("Select a 30 FPS input and enter full screen.")
            alert.beginSheetModal(for:window);return
        }
        prepareMotion(testing:.renderers)
    }
    @objc func compareMotion() {
        if benchmark {finishTest(cancelled:true);return}
        prepareMotion(testing:.versions)
    }
    @objc func toggleGeneration() {
        guard !benchmark else {return}
        if generate.state == .on {endGeneration();reveal();return}
        prepareMotion(testing:.none)
    }
    func prepareMotion(testing:MotionBenchmark) {
        guard canGenerate else {
            let alert = NSAlert()
            alert.messageText = L("Frame generation requires 30 FPS input.")
            alert.informativeText = L("Select Direct or Direct + FX, NV12 and VSync on a 60 Hz display. Allow a few seconds for the measurement.")
            alert.beginSheetModal(for:window);return
        }
        guard !buildingMotion else {return}
        motionNote = "";reveal()
        func start() {
            guard canGenerate,!benchmark else {return}
            if testing != .none {beginTest(latency:true,motionTest:testing)}
            else {generate.state = .on;syncOptions();setRoute(.generated)}
        }
        if motion != nil {start();return}
        buildingMotion = true
        let device = gpu
        DispatchQueue.global(qos:.userInitiated).async {
            let candidate = Motion(device)
            let ready = candidate?.probe() == true
            DispatchQueue.main.async {
                self.buildingMotion = false
                guard ready else {self.endGeneration(L("Metal test failed. Using the standard preview."));return}
                self.motion = candidate;start()
            }
        }
    }
    func unsafeGeneration(_ s:Sample) -> Bool {
        let tooSlow = s.received >= 8 && (s.presented < s.received-2 ||
            s.generated < Int(0.75*Double(s.received)) || s.failures > 0)
        slowMotion = tooSlow ? slowMotion+1:0
        return slowMotion >= 3 || (s.received >= 8 && s.presented == 0)
    }
    func generationStep(_ s:Sample,ready:Bool,good:Bool) -> Bool {
        guard generate.state == .on else {return false}
        guard good else {setRoute(.direct);return true}
        guard canGenerate else {endGeneration(L("Signal changed. Turned off 30 → 60."));return false}
        guard motion != nil else {return false}
        if route == .generated && ready && unsafeGeneration(s) {
            endGeneration(L("Frame rate dropped. Turned off 30 → 60."));return false
        }
        setRoute(.generated);return true
    }
    func cancelPair() {
        pairWork?.cancel();pairWork = nil;pairClock = PairClock()
        pairRevision += 1
    }
    // Reserve exactly one main-queue wake-up. A newer input waits in the
    // capture mailbox while the original is pending. Recheck after each draw.
    func queuePair() {
        guard route == .generated,pairWork == nil,window.occlusionState.contains(.visible) else {return}
        let now = CACurrentMediaTime()
        let deadline:Double
        if let pending = sequence.pending {
            deadline = PairClock.original(midpoint:lastMidpoint,arrival:pending.arrival,now:now)
        } else if let arrival = capture.newestArrival {
            deadline = pairClock.midpoint(arrival:arrival,now:now)
        } else {return}
        let revision = pairRevision
        let job = DispatchWorkItem { [weak self] in
            guard let self,revision == self.pairRevision,self.route == .generated else {return}
            self.pairWork = nil
            guard self.window.occlusionState.contains(.visible) else {return}
            let wasPending = self.sequence.pending != nil
            let frameBefore = self.capture.newestArrival
            if !wasPending {self.lastMidpoint = CACurrentMediaTime()}
            self.screen.draw()
            guard self.route == .generated,revision == self.pairRevision else {return}
            // A suppressed MTKView draw must never spin the main queue.
            if (wasPending && self.sequence.pending != nil) ||
                (!wasPending && frameBefore != nil && self.capture.newestArrival == frameBefore) {
                self.endGeneration(L("Preview unavailable. Frame generation is off."))
                return
            }
            self.queuePair()
        }
        pairWork = job
        DispatchQueue.main.asyncAfter(deadline:.now()+max(0,deadline-now),execute:job)
    }
    func generationInput(now:Double) -> (FramePair,FramePair?)? {
        var input:FramePair?
        if sequence.pending == nil {
            let (pair,epoch) = capture.take()
            if let (frame,arrival) = pair {input = FramePair(image:frame,arrival:arrival,epoch:epoch)}
        }
        return sequence.next(input,now:now)
    }
}
