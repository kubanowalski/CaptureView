import AppKit
import MetalKit

extension Preview {
    var refreshHz:Int {window.screen?.maximumFramesPerSecond ?? 0}
    var optimized:Bool {fast.state == .on && !fallback}
    var testRoute:Route? {benchmark ? legs[trialIndex].path ?? frozenRoute : nil}

    var recoveryLabel:String {
        guard !benchmark && !route.interpolates && fallback && fast.state == .on && usingSync else {return ""}
        if let n = protection.remaining {return L(" · Retrying after ") + String(n) + L(" s of stable playback")}
        return L(" · Standard mode (⌘U)")
    }
    func timedTarget(arrival:Double,now:Double) -> Double? {
        let stamp = capture.presentationTime
        return clock.target(arrival:arrival,now:now,shown:stamp.time,period:1.0/60,source:stamp.source)
    }
    func setRoute(_ value:Route) {
        guard value != route else {return}
        link?.invalidate();link = nil
        cancelPair()
        sequence = MotionSequence();slowMotion = 0
        clock = PresentationClock();watch = TimingGuard()
        cadence = Cadence();settle = 2;route = value
        lastTick = CACurrentMediaTime()
        switch value {
        case .legacy, .reference:
            cadence = Cadence(confirmed:true)
            let display = window.displayLink(target:self,selector:#selector(tick(_:)))
            display.preferredFrameRateRange = CAFrameRateRange(minimum:60,maximum:60,preferred:60)
            display.add(to:.main,forMode:.common)
            link = display
        case .generated:
            if capture.hasFrame {queuePair()}
        default: break
        }
        if value != .generated && link == nil && capture.hasFrame {
            DispatchQueue.main.async { [weak self] in
                guard let self,self.route != .generated,self.link == nil,self.capture.hasFrame else {return}
                self.screen.draw()
            }
        }
    }
    func stopPacing() {setRoute(.direct)}
    func updatePacing(_ s:Sample,visible:Bool,dt:Double) {
        rate.observe(meanMS:s.meanMS,frames:s.received)
        let good = visible && !window.inLiveResize && dt <= 1.6
        let ready = good && settle == 0 && usingSync && (59...61).contains(refreshHz)
        if let fixed = testRoute {
            guard good else {setRoute(.direct);return}
            guard rate.hz == testHz,refreshHz == testRefresh else {
                if rate.hz != 0 {testFailure = L("The input or display rate changed.")}
                return
            }
            if fixed.interpolates && (motion == nil || !canGenerate) {
                testFailure = L("Frame generation unavailable.");return
            }
            setRoute(fixed)
            if ready && fixed.interpolates && unsafeGeneration(s) {testFailure = L("GPU performance dropped.")}
            if ready && fixed == .timed && watch.unstable(s,seconds:dt,hz:rate.hz) {
                protection.fail(watch.reason);testFailure = L("Uneven frame pacing.")
            }
            return
        }
        if generationStep(s,ready:ready,good:good) {return}
        let allowed = rate.hz == 30 && pace.state == .on
        if ready && route == .timed
            && watch.unstable(s,seconds:dt,hz:rate.hz) {
            protection.fail(watch.reason)
        } else if !benchmark {
            protection.monitor(s,seconds:dt,hz:rate.hz,enabled:ready && allowed && fast.state == .on)
        }
        let wanted = Route.select(hz:rate.hz,refresh:refreshHz,sync:usingSync,
                                  pace:pace.state == .on || (testingRoute && benchmark),
                                  optimized:optimized,visible:good)
        setRoute(wanted)
    }
    func arrived() {
        if route == .generated {queuePair();return}
        if link != nil {
            if CACurrentMediaTime()-lastTick <= 0.1 {return}
            if benchmark {testFailure = L("Display refresh interrupted.")}
            stopPacing()
            return
        }
        if capture.hasFrame {screen.draw()}
    }
    @objc func toggleFast() {
        guard rate.hz != 60,!benchmark,!profileID.isEmpty else {return}
        fast.state = fast.state == .on ? .off:.on
        defaults.set(fast.state == .on,forKey:profileID+".fast")
        protection = RouteRecovery(); if !route.interpolates {stopPacing()};settle = 2
        syncOptions();reveal()
    }
    @objc func compareRoutes() {
        if benchmark {finishTest(cancelled:true);return}
        guard measuring, modes.isEnabled else {return}
        guard [30,60].contains(rate.hz),(59...61).contains(refreshHz) else {
            let alert = NSAlert()
            alert.messageText = L("This comparison requires a 60 Hz display and stable 30 or 60 FPS input.")
            alert.informativeText = L("Wait a few seconds after the picture appears and try again.")
            alert.beginSheetModal(for:window);return
        }
        beginTest(latency:true,routes:rate.hz == 30)
    }
}
