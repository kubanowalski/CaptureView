import Cocoa
import MetalKit
import CoreImage
import AVFoundation

final class Preview:NSObject,NSApplicationDelegate,NSWindowDelegate,MTKViewDelegate {
    let cover = NSView(),note = NSTextField(wrappingLabelWithString:L("Looking for a USB Video card…"))
    let cameraAccess = NSMenuItem(title:L("Camera"),action:#selector(askCamera),keyEquivalent:"")
    let micAccess = NSMenuItem(title:L("Microphone"),action:#selector(askMic),keyEquivalent:"")
    let keepAwake = NSMenuItem(title:L("Keep the display awake during play"),action:#selector(toggleAwake),keyEquivalent:"k")
    let displayHold = ScreenAwake()
    let compareFrames = NSMenuItem(title:L("Compare frame generation"),action:#selector(compareMotion),keyEquivalent:"p")
    let compareRenderers = NSMenuItem(title:L("Direct and Direct + FX at 30 → 60"),action:#selector(compareMotionRenderers),keyEquivalent:"3")
    var motionTestKind = MotionBenchmark.none
    var testingMotion:Bool {motionTestKind != .none}
    var originalMotion = false, frozenRoute = Route.direct
    var testFailure = "",testHz = 0,testRefresh = 0
    var trialLength:Double {motionTestKind.duration}
    var pairWork:DispatchWorkItem?,pairClock = PairClock(),pairRevision = 0,lastMidpoint = 0.0
    let generate = NSMenuItem(title:L("Generate frames 30 → 60 (beta)"),action:#selector(toggleGeneration),keyEquivalent:"g")
    var motionNoteUntil = 0.0
    var motion:Motion?,sequence = MotionSequence(),slowMotion = 0,buildingMotion = false,motionNote = ""
    var freshVideo = false
    let pace = NSMenuItem(title:L("Even pacing at 30 FPS"),action:#selector(togglePacing),keyEquivalent:"j")
    var installed = false,opening = false,permissionBusy = false,soundGeneration = 0
    var pendingScan:DispatchWorkItem?,waitingFor:Consent?
    let fast = NSMenuItem(title:L("Optimize latency at 30 FPS"),action:#selector(toggleFast),keyEquivalent:"u")
    let routeTest = NSMenuItem(title:L("Compare 30 FPS pacing"),action:#selector(compareRoutes),keyEquivalent:"y")
    let adaptive = NSMenuItem(title:L("Adaptive sharpening for Direct 720p"),action:#selector(toggleDetail),keyEquivalent:"e")
    let snapshot = NSMenuItem(title:L("Save Source Frame…"),action:#selector(saveFrame),keyEquivalent:"s")
    var shotPending = false,shotBusy = false
    var profileID = ""
    var rate = InputRate(),watch = TimingGuard(),clock = PresentationClock()
    var route = Route.direct
    var protection = RouteRecovery(),originalProtection = RouteRecovery()
    var fallback:Bool {protection.active}
    var testingRoute = false,originalFast = false
    var link:CADisplayLink?,lastTick = 0.0
    var cadence = Cadence(),recovery = Recovery()
    let capture = Capture(), audio = CardAudio(), metrics = Metrics()
    lazy var spatial = Spatial(device:gpu)
    let space = CGColorSpace(name:CGColorSpace.sRGB)!
    let hud = PerformanceView(frame:.zero)
    let preset = NSMenuItem(title:L("Direct • 720p60 with VSync"),action:#selector(playDirect),keyEquivalent:"1")
    let analysis = NSMenuItem(title:L("Compare consecutive frames"),action:#selector(option(_:)),keyEquivalent:"i")
    let nv = NSMenuItem(title:L("Prefer NV12"),action:#selector(option(_:)),keyEquivalent:"")
    let overlay = NSMenuItem(title:L("Show statistics"),action:#selector(option(_:)),keyEquivalent:"d")
    var direct:Direct?
    var directStatus = "checking"
    let vsync = NSMenuItem(title:L("Vertical synchronization"),action:#selector(option(_:)),keyEquivalent:"")
    let lagTest = NSMenuItem(title:L("Compare with VSync"),action:#selector(compareLatency),keyEquivalent:"t")
    var legs:[TestLeg] = [], completed:[TrialResult] = []
    var originalSync = true, testingLatency = false
    var usingSync:Bool {vsync.state == .on}
    let test = NSMenuItem(title:L("Compare scaling"),action:#selector(compare),keyEquivalent:"b")
    lazy var guide = GuidePanel(self)
    let modeButton = NSButton(title:L("Picture mode"),target:nil,action:nil)
    let optionsButton = NSButton(title:L("Options"),target:nil,action:nil)
    let testButton = NSButton(title:L("Tests"),target:nil,action:nil)
    let helpButton = NSButton(title:L("Help"),target:nil,action:nil)
    var compactTools = false
    let cleanWindow = NSMenuItem(title:L("Auto-hide controls in window"),action:#selector(toggleCleanWindow),keyEquivalent:"0")
    let sharpValue = NSTextField(labelWithString:"")
    let refreshItem = NSMenuItem(title:L("Refresh card"),action:#selector(refresh),keyEquivalent:"r")
    let logsItem = NSMenuItem(title:L("Open logs"),action:#selector(logs),keyEquivalent:"l")
    var lastPixel = ""
    var appliedNV12 = true
    var pendingPixelChange:Bool {appliedNV12 != (nv.state == .on)}
    var actualScaler = "—", previousLabel = ""
    var settle = 2, benchmark = false, originalScaler = 0, trialIndex = 0, stalled = 0
    var trial = Trial(), results = [String](), testID = ""
    var testCanvas = CGSize.zero, testFull = false, testSound = false
    var requested:String {TestLeg.names[max(0,scaler.indexOfSelectedItem)]}
    let defaults = UserDefaults.standard
    let gpu = MTLCreateSystemDefaultDevice()!
    lazy var commands = gpu.makeCommandQueue()!
    lazy var context = CIContext(mtlCommandQueue:commands,options:[.cacheIntermediates:false])
    lazy var screen = MTKView(frame:.zero,device:gpu)
    let window = NSWindow(contentRect:NSMakeRect(0,0,1160,748),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
    let modes = NSPopUpButton(), scaler = NSPopUpButton()
    let sharp = NSSlider(value:0.35,minValue:0,maxValue:1,target:nil,action:nil)
    let volume = NSSlider(value:0.45,minValue:0,maxValue:1,target:nil,action:nil)
    let sound = NSButton(checkboxWithTitle:L("Sound"),target:nil,action:nil)
    let status = NSTextField(labelWithString:L("Waiting for access to the card…"))
    let stats = NSTextField(labelWithString:"")
    let full = NSButton(title:L("Full Screen"),target:nil,action:nil)
    let top = NSView(), bottom = NSView()
    var topInset:NSLayoutConstraint!, bottomInset:NSLayoutConstraint!
    var hide:Timer?
    var monitor:Any?
    var choices:[Mode] = []
    var active = "", attempts = 0, matched = false
    var measuring = false {
        didSet { if !measuring {if generate.state == .on {endGeneration()};stopAwake();stopPacing();rate = InputRate();protection = RouteRecovery();shotPending = false} }
    }
    var last = CACurrentMediaTime(), soundOn = false
    var fullscreen:Bool {window.styleMask.contains(.fullScreen)}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationWillTerminate(_ notification:Notification) {stopAwake();link?.invalidate();cancelPair();metrics.flush()}
    func applicationDidFinishLaunching(_ notification:Notification) {
        defaults.register(defaults:["keepAwake431":true,"pace43":true,"sync42":true,"nv12":true,"sharp":0.35,"volume":0.45,"scaler42":3,"audio":false])
        window.title = metrics.ready ? "CaptureView 5.0.1" : L("CaptureView 5.0.1 • CSV write error")
        window.delegate = self
        window.minSize = NSMakeSize(950,450)
        window.appearance = NSAppearance(named:.darkAqua)
        window.backgroundColor = Design.canvas
        window.titlebarAppearsTransparent = true
        window.collectionBehavior = .fullScreenPrimary
        window.acceptsMouseMovedEvents = true
        installMenus()
        let root = window.contentView!
        screen.framebufferOnly = false
        screen.isPaused = true
        screen.enableSetNeedsDisplay = false
        screen.delegate = self
        screen.colorspace = space
        capture.analyze(analysis.state == .on)
        applyLatency()
        hud.isHidden = overlay.state == .off
        modes.target = self; modes.action = #selector(start); modes.isEnabled = false
        modes.toolTip = L("Input mode advertised by the card. Actual FPS appears at the bottom.")
        scaler.addItems(withTitles:TestLeg.names)
        scaler.autoenablesItems = false
        scaler.item(at:2)?.isEnabled = spatial.available
        scaler.item(at:3)?.isEnabled = false
        scaler.item(at:4)?.isEnabled = false
        let device = gpu
        DispatchQueue.global(qos:.userInitiated).async {
            let candidate = Direct(device)
            let ready = candidate?.probe() == true
            DispatchQueue.main.async {
                self.directStatus = ready ? "ready" : "unsupported"
                if ready {
                    self.direct = candidate
                    self.scaler.item(at:3)?.isEnabled = true
                    self.scaler.item(at:4)?.isEnabled = self.spatial.available
                    let selected = self.preferredScaler
                    if !self.benchmark && (selected == 3 || (selected == 4 && self.spatial.available)) {self.scaler.selectItem(at:selected)}
                }
                self.syncOptions()
            }
        }
        let index = defaults.integer(forKey:"scaler42")
        scaler.selectItem(at:(0...(spatial.available ? 2 : 1)).contains(index) ? index : 0)
        scaler.target = self; scaler.action = #selector(pictureChanged)
        scaler.toolTip = L("Scale the picture to fit the window while preserving its aspect ratio")
        sharp.doubleValue = defaults.double(forKey:"sharp")
        sharp.target = self; sharp.action = #selector(pictureChanged)
        sharp.toolTip = L("Luma sharpening. Move all the way left to turn it off.")
        sound.target = self; sound.action = #selector(toggleAudio)
        sound.toolTip = L("Monitor USB Digital Audio through the default Mac audio output")
        volume.doubleValue = defaults.double(forKey:"volume")
        volume.target = self; volume.action = #selector(volumeChanged)
        volume.toolTip = L("Monitor volume"); volume.isEnabled = false
        full.target = self; full.action = #selector(toggle)
        let bar = buildToolbar()
        stats.lineBreakMode = .byTruncatingTail
        stats.setContentCompressionResistancePriority(.init(600),for:.horizontal)
        stats.font = .monospacedDigitSystemFont(ofSize:12,weight:.medium)
        stats.textColor = Design.secondary
        stats.toolTip = L("The change count is an estimate. Still scenes and slow movements can look identical.")
        status.font = .monospacedDigitSystemFont(ofSize:13,weight:.semibold)
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        for v in [screen,top,bottom] {v.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(v)}
        for v in [top,bottom] {Design.style(v,background:Design.surface.withAlphaComponent(0.98))}
        bar.translatesAutoresizingMaskIntoConstraints = false; top.addSubview(bar)
        for v in [stats,status] {v.translatesAutoresizingMaskIntoConstraints = false; bottom.addSubview(v)}
        topInset = screen.topAnchor.constraint(equalTo:root.topAnchor,constant:64)
        bottomInset = screen.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-36)
        NSLayoutConstraint.activate([
            topInset,bottomInset,screen.leadingAnchor.constraint(equalTo:root.leadingAnchor),screen.trailingAnchor.constraint(equalTo:root.trailingAnchor),
            top.topAnchor.constraint(equalTo:root.topAnchor),top.leadingAnchor.constraint(equalTo:root.leadingAnchor),top.trailingAnchor.constraint(equalTo:root.trailingAnchor),top.heightAnchor.constraint(equalToConstant:64),
            bottom.bottomAnchor.constraint(equalTo:root.bottomAnchor),bottom.leadingAnchor.constraint(equalTo:root.leadingAnchor),bottom.trailingAnchor.constraint(equalTo:root.trailingAnchor),bottom.heightAnchor.constraint(equalToConstant:36),
            bar.leadingAnchor.constraint(equalTo:top.leadingAnchor,constant:14),bar.trailingAnchor.constraint(equalTo:top.trailingAnchor,constant:-14),bar.centerYAnchor.constraint(equalTo:top.centerYAnchor),
            modes.widthAnchor.constraint(equalToConstant:244),sharp.widthAnchor.constraint(equalToConstant:88),volume.widthAnchor.constraint(equalToConstant:78),
            stats.widthAnchor.constraint(lessThanOrEqualTo:bottom.widthAnchor,multiplier:0.58),
            status.leadingAnchor.constraint(equalTo:bottom.leadingAnchor,constant:16),status.centerYAnchor.constraint(equalTo:bottom.centerYAnchor),
            stats.trailingAnchor.constraint(equalTo:bottom.trailingAnchor,constant:-16),stats.centerYAnchor.constraint(equalTo:bottom.centerYAnchor),
            status.trailingAnchor.constraint(lessThanOrEqualTo:stats.leadingAnchor,constant:-12)])
        hud.install(in:root,defaults:defaults)
        installConnectionUI()
        window.center(); window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.mouseMoved,.leftMouseDown,.leftMouseDragged]) { [weak self] event in
            if let self, event.window == self.window && self.autoHideBars {self.reveal()}
            return event
        }
        capture.draw = { [weak self] in
            guard let self else {return}
            self.arrived()
        }
        capture.error = { [weak self] message in
            guard let self else {return}
            self.opening = false; self.measuring = false
            self.modes.isEnabled = !self.choices.isEmpty;self.explain(message)
        }
        capture.state = { [weak self] actual,count,ok in
            guard let self else {return}
            self.modes.isEnabled = true; self.active = actual; self.attempts = count; self.matched = ok
            self.opening = false
            let initial = self.capture.report()
            if initial.received > 0 {
                self.cover.isHidden = true;self.hud.isHidden = self.overlay.state != .on
            } else {self.explain(L("No signal from the card. Checking the connection…"))}
            if self.defaults.bool(forKey:"audio") && !self.soundOn && self.sound.isEnabled {self.access(.audio,explicit:false)}
            self.last = CACurrentMediaTime(); self.measuring = true;self.guide.refresh()
            self.status.stringValue = ok ? L("Measuring…") : L("Card selected ") + actual
            if ok && self.choices.indices.contains(self.modes.indexOfSelectedItem) {self.defaults.set(self.choices[self.modes.indexOfSelectedItem].name,forKey:"mode")}
            self.reveal()
        }
        installed = true;fitToolbar()
        access(.video,explicit:false)
        Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.report() }
    }
    @objc func start() {
        guard modes.isEnabled && choices.indices.contains(modes.indexOfSelectedItem) else {return}
        opening = true;measuring = false; modes.isEnabled = false;stopPacing()
        status.stringValue = L("Setting input mode…"); stats.stringValue = ""
        if benchmark {finishTest(cancelled:true)}
        hud.reset();settle = 2
        let mode = choices[modes.indexOfSelectedItem]
        loadProfile(mode)
        appliedNV12 = nv.state == .on
        capture.start(mode,nv12:appliedNV12)
    }
    @objc func logs() {NSWorkspace.shared.open(metrics.path)}
    @objc func toggle() {window.toggleFullScreen(nil)}
    @objc func pictureChanged() {
        if generate.state == .on {
            if ![3,4].contains(scaler.indexOfSelectedItem) {endGeneration()}
            else {settle = 2}
        }
        if ![2,4].contains(scaler.indexOfSelectedItem) {spatial.reset()}
        settle = 2
        saveProfile()
        defaults.set(sharp.doubleValue,forKey:"sharp")
        defaults.set(scaler.indexOfSelectedItem,forKey:"scaler42")
        syncOptions()
    }
    @objc func volumeChanged() {
        defaults.set(volume.doubleValue,forKey:"volume");audio.volume(volume.floatValue)
    }
    @objc func toggleAudio() {
        if sound.state == .off {
            defaults.set(false,forKey:"audio");stopSound();return
        }
        sound.state = .off
        access(.audio,explicit:true)
    }
    func windowDidResize(_ notification:Notification) {hud.reposition();fitToolbar()}
    func windowDidChangeOcclusionState(_ notification:Notification) {
        settle = 2;hud.reset()
        if !window.occlusionState.contains(.visible) {stopAwake();stopPacing()}
    }
    func windowDidChangeScreen(_ notification:Notification) {
        guard installed else {return}
        stopPacing();settle = 2
        if benchmark {
            trialIndex = 0;completed.removeAll();results.removeAll()
            testID = String(Int(Date().timeIntervalSince1970))
            nextTrial()
        }
    }
    func windowDidMiniaturize(_ notification:Notification) {stopAwake()}
    func windowWillClose(_ notification:Notification) {stopAwake()}
    func applicationDidHide(_ notification:Notification) {stopAwake()}
    func windowDidEnterFullScreen(_ notification:Notification) {
        topInset.constant = 0;bottomInset.constant = 0; setFullLabel(true); reveal()
    }
    func windowWillExitFullScreen(_ notification:Notification) {
        hide?.invalidate();top.isHidden = false;bottom.isHidden = false
        setFullLabel(false)
    }
    func windowDidExitFullScreen(_ notification:Notification) {applyBarLayout();reveal()}
    func reveal() {
        hide?.invalidate();top.isHidden = false;bottom.isHidden = false
        guard autoHideBars else {return}
        hide = Timer.scheduledTimer(withTimeInterval:2.5,repeats:false) { [weak self] _ in
            guard let self,self.autoHideBars,self.measuring,self.cover.isHidden,!self.guide.popup.isShown else {return}
            self.top.isHidden = true;self.bottom.isHidden = true
            if self.fullscreen && self.window.isKeyWindow {NSCursor.setHiddenUntilMouseMoves(true)}
        }
    }
    @objc func playDirect() {
        guard !benchmark,modes.isEnabled else {return}
        guard direct != nil else {
            status.stringValue = L("Direct is unavailable or the GPU check is still running.")
            reveal()
            return
        }
        guard let i = choices.firstIndex(where:{$0.preferred && $0.subtype == "420v"}) ?? choices.firstIndex(where:{$0.preferred}) else {return}
        let needsRestart = !appliedNV12 || modes.indexOfSelectedItem != i || lastPixel != "NV12"
        nv.state = .on;vsync.state = .on;analysis.state = .off
        defaults.set(true,forKey:"nv12");defaults.set(true,forKey:"sync42");defaults.set(false,forKey:"analysis")
        capture.analyze(false)
        modes.selectItem(at:i);loadProfile(choices[i]);scaler.selectItem(at:3)
        pictureChanged();applyLatency();syncOptions()
        if needsRestart {start()}
        reveal()
    }
    func applyLatency() {
        // Limit drawable depth only. Never discard an incoming frame on a pending GPU callback.
        if !usingSync {if generate.state == .on {endGeneration()};stopPacing()}
        (screen.layer as? CAMetalLayer)?.displaySyncEnabled = usingSync
        (screen.layer as? CAMetalLayer)?.maximumDrawableCount = 3
    }
    func syncOptions() {
        updateToolbar()
        guide.refresh()
    }
    @objc func option(_ sender:NSMenuItem) {
        guard let key = sender.representedObject as? String,
              let item = [nv,analysis,overlay,vsync].first(where:{$0.representedObject as? String == key}) else {return}
        if item === nv && !modes.isEnabled {return}
        item.state = item.state == .on ? .off : .on
        defaults.set(item.state == .on,forKey:key)
        if item === vsync {protection = RouteRecovery();applyLatency()}
        if item === analysis {capture.analyze(item.state == .on)}
        if item === nv {syncOptions();return}
        if item === overlay {hud.isHidden = item.state == .off || !cover.isHidden}
        settle = 2;syncOptions()
    }
    @objc func compare() {beginTest(latency:false)}
    @objc func compareLatency() {beginTest(latency:true)}
    func beginTest(latency:Bool,routes:Bool = false,motionTest:MotionBenchmark = .none) {
        if benchmark {finishTest(cancelled:true);return}
        guard measuring,modes.isEnabled,!shotBusy,!shotPending,!buildingMotion else {return}
        guard rate.hz != 0 else {status.stringValue = L("Wait for the FPS measurement.");reveal();return}
        if generate.state == .on && motionTest == .none {
            let alert = NSAlert();alert.messageText = L("Turn off frame generation with ⌘G before running this test.")
            alert.beginSheetModal(for:window);return
        }
        testingLatency = latency;testingRoute = routes;motionTestKind = motionTest
        originalMotion = generate.state == .on
        testHz = rate.hz;testRefresh = refreshHz
        frozenRoute = Route.select(hz:testHz,refresh:testRefresh,sync:latency || usingSync,
                                   pace:pace.state == .on,optimized:false,visible:true)
        originalFast = fast.state == .on;originalProtection = protection
        originalSync = usingSync
        let canUseDirect = direct != nil && lastPixel == "NV12"
        legs = TestLeg.plan(latency:latency,fx:spatial.available,direct:canUseDirect,quick:false,sync:originalSync)
        originalScaler = scaler.indexOfSelectedItem
        if motionTest == .versions {legs = TestLeg.motionPlan(scaler:originalScaler)}
        if motionTest == .renderers {legs = MotionBenchmark.rendererPlan}
        if routes {legs = TestLeg.compareRoutes(scaler:originalScaler,hz:rate.hz)}
        testID = String(Int(Date().timeIntervalSince1970))
        testCanvas = screen.drawableSize;testFull = fullscreen;testSound = soundOn
        benchmark = true; trialIndex = 0; results.removeAll();completed.removeAll()
        compareRenderers.title = L("Stop comparison")
        compareFrames.title = L("Stop comparison")
        routeTest.title = L("Stop comparison")
        test.title = L("Stop comparison")
        lagTest.title = L("Stop test")
        for item in [nv,analysis,vsync,preset,fast,adaptive,snapshot,generate,pace] {item.isEnabled = false}
        modes.isEnabled = false; scaler.isEnabled = false; sharp.isEnabled = false
        syncOptions();nextTrial()
    }
    func nextTrial() {
        trial = Trial(); stalled = 0;settle = 2;testFailure = ""
        let leg = legs[trialIndex]
        stopPacing()
        protection = RouteRecovery()
        fast.state = leg.path == .timed ? .on:.off
        generate.state = leg.path?.interpolates == true ? .on:.off
        vsync.state = leg.sync ? .on:.off
        applyLatency()
        scaler.selectItem(at:leg.scaler);syncOptions();hud.isHidden = false;hud.reset()
        if window.occlusionState.contains(.visible) {setRoute(leg.path ?? frozenRoute)}
    }
    func finishTest(cancelled:Bool) {
        let id = testID
        let failedMotion = testingMotion && !testFailure.isEmpty
        benchmark = false; testID = ""
        stopPacing()
        fast.state = originalFast ? .on:.off
        generate.state = originalMotion && !failedMotion ? .on:.off
        if testingRoute {
            let checked = completed.count == 2 && completed.last?.stable == true
            protection = originalProtection.afterTest(cancelled:cancelled,enabled:originalFast,verified:checked,trial:protection)
        } else {protection = originalProtection}
        compareRenderers.title = L("Direct and Direct + FX at 30 → 60")
        compareFrames.title = L("Compare frame generation")
        routeTest.title = L("Compare 30 FPS pacing")
        test.title = L("Compare scaling")
        lagTest.title = L("Compare with VSync")
        vsync.state = originalSync ? .on:.off
        applyLatency()
        for item in [nv,analysis,vsync,preset,fast,adaptive,snapshot,generate,pace] {item.isEnabled = true}
        modes.isEnabled = true;scaler.isEnabled = true;sharp.isEnabled = true
        hud.isHidden = overlay.state == .off
        scaler.selectItem(at:originalScaler);syncOptions();settle = 2
        if ![2,4].contains(originalScaler) {spatial.reset()}
        if generate.state == .on && canGenerate && window.occlusionState.contains(.visible) {setRoute(.generated)}
        if !cancelled {
            let alert = NSAlert()
            alert.messageText = testingMotion ? L("Frame generation 30 → 60") : testingRoute ? L("Comparing 4.3.1 and 4.4.1") : testingLatency ? L("Preview latency") : L("Scaling comparison")
            let extra = testingLatency ? L(" All trials used VSync.") : ""
            let tip:String
            switch motionTestKind {
            case .renderers:
                alert.messageText = L("Direct and Direct + FX at 30 → 60")
                tip = MotionBenchmark.report(completed)
            case .versions:
                alert.messageText += " · "+TestLeg.names[originalScaler]
                tip = TrialResult.motionGuidance(completed)
            case .none:
                tip = testingRoute && completed.count != 2 ? L("Incomplete comparison. Wait for the picture to stabilize and try again.") : TrialResult.guidance(completed)
            }
            let summary = results.joined(separator:"\n\n") + "\n\n" + tip + extra + (failedMotion ? L(" Frame generation disabled.") : L(" Settings restored."))
            let compact = motionTestKind == .renderers && !failedMotion
            let visibleReport = compact ? tip+L("\n\nSettings restored.") : summary
            let heading = (modes.titleOfSelectedItem ?? "") + L("   Output ") + lastPixel + "   " + String(Int(testCanvas.width)) + " × " + String(Int(testCanvas.height))
            metrics.summary(heading + "\n" + alert.messageText + "\n\n" + summary + "\n",id:id)
            displayReport(alert,heading:heading,text:visibleReport,fullReport:heading+"\n"+alert.messageText+"\n\n"+summary)
        }
    }
    func report() {
        let now = CACurrentMediaTime(), dt = now-last
        guard measuring,dt >= 0.65 else {return}
        last = now
        let s = capture.report(), input = Double(s.received)/dt, output = Double(s.presented)/dt
        lastPixel = s.pixel
        let size = "\(s.width)x\(s.height)"
        guard choices.indices.contains(modes.indexOfSelectedItem) else {return}
        let mode = choices[modes.indexOfSelectedItem]
        let time = ISO8601DateFormatter().string(from:Date())
        let visible = window.occlusionState.contains(.visible)
        let sampledRoute = route, backedOff = fallback
        let recoverySnapshot = protection, shifts = clock.adjustments
        let paced = route == .legacy || route == .timed
        if recovery.shouldRetry(frames:s.received,visible:visible) {scan();return}
        if s.received > 0 && !cover.isHidden {
            cover.isHidden = true;hud.isHidden = !benchmark && overlay.state == .off
        } else if s.received == 0 && recovery.empty >= 3 && cover.isHidden {
            if benchmark {finishTest(cancelled:true)}
            explain(L("No signal. Check USB and click Refresh card."))
        }
        freshVideo = s.received > 0 && s.presented > 0
        updateAwake()
        updatePacing(s,visible:visible,dt:dt)
        updateRateLabel(mode)
        let canvas = screen.drawableSize
        let label = "\(visible) \(fullscreen) \(canvas) \(actualScaler) \(soundOn) \(s.pixel) \(size)"
        if label != previousLabel {settle = 2;previousLabel = label}
        let stable = sampledRoute == route && visible && !window.inLiveResize && settle == 0 && dt < 1.6 && s.received > 0 && s.presented > 0 && !s.latency.isEmpty
        if settle > 0 {settle -= 1}
        let median = number(percentile(s.latency,0.50)), p95 = number(percentile(s.latency,0.95))
        let gpuTime = number(percentile(s.gpu,0.50))
        var fields:[String] = [time,mode.name,active,size,String(fullscreen),String(sharp.doubleValue),String(dt),
                               String(input),String(output),String(s.drops),String(s.skipped),String(s.meanMS),String(1000*s.peak),
                               String(window.screen?.maximumFramesPerSecond ?? 0),String(visible),actualScaler,String(soundOn),
                               String(s.exact),String(s.similar),String(s.changed),String(attempts),String(Int(canvas.width)),String(Int(canvas.height))]
        fields += [s.pixel,requested,"false",String(analysis.state == .on),median,p95,gpuTime,number(percentile(s.gpu,0.95)),String(s.busy),String(s.failures),number(percentile(s.intervals,0.95)),testID,String(stable),spatial.correction]
        let condition = benchmark ? legs[trialIndex].description : ""
        fields += [String(usingSync),number(percentile(s.drawable,0.5)),number(percentile(s.delivery,0.5)),number(percentile(s.encoding,0.5)),number(percentile(s.submitted,0.5)),condition,directStatus,String(paced),String(displayHold.active)]
        let thresholdHz = rate.hz
        fields += [String(rate.hz),sampledRoute.rawValue,String(backedOff),String(useDetail && actualScaler == "Direct"),number(percentile(s.intervals,0.99)),String(s.intervals.filter{FrameGap.long($0,hz:thresholdHz)}.count)]
        fields += [recoverySnapshot.reason,String(recoverySnapshot.attempts),recoverySnapshot.remaining.map(String.init) ?? "",String(shifts)]
        let totalFPS = output + Double(s.generated)/dt
        fields += [String(s.generated),String(totalFPS),number(percentile(s.combinedIntervals,0.95)),number(percentile(s.generationGPU,0.50))]
        let panelHz = sampledRoute.interpolates ? 60:rate.hz
        fields += [number(percentile(s.combinedIntervals,0.99)),String(s.combinedIntervals.filter{FrameGap.long($0,hz:panelHz)}.count)]
        fields += [String(s.missingPresentation),String(s.commandErrors),benchmark ? String(trialIndex+1):"",String(guide.popup.isShown)]
        metrics.write(fields)
        status.textColor = matched && input > mode.fps*0.9 ? Design.accent : .systemOrange
        let source = rate.limited(mode.fps) ? L("Card %.1f of 60 FPS") : L("Card %.1f FPS")
        let extra = sampledRoute.interpolates ? String(format:L("  (+%.1f from GPU)"),Double(s.generated)/dt) : ""
        status.stringValue = s.received == 0 ? L("No video from card") : (matched ? "" : L("Different mode  ·  ")) + size + String(format:"   "+source+L("   →   Display %.1f FPS"),input,totalFPS) + extra
        let path = (requested == actualScaler ? actualScaler : requested + " → " + actualScaler) + (usingSync ? " · VSync" : L(" · VSync off"))
        let details = analysis.state == .on ? String(format:L("  ·  Changes ≈ %.1f/s"),Double(s.changed)/dt) : ""
        let delay = median.isEmpty ? "—" : median+" ms"
        stats.stringValue = "\(path)  ·  "+L("Latency")+" \(delay)" + route.label + recoveryLabel + details
        if buildingMotion && generate.state == .on {stats.stringValue = L("Checking frame generation on the GPU…")}
        if now < motionNoteUntil && !motionNote.isEmpty {stats.stringValue = motionNote}
        if displayHold.failed {stats.stringValue = L("macOS could not keep the display awake")}
        stats.toolTip = s.pixel+"  ·  "+String(format:L("Median from capture to display. Identical frames %@, similar %@."),String(s.exact),String(s.similar))
        guide.refresh()
        if !benchmark {
            let allowFast = rate.hz == 30
            let testName = rate.hz == 60 ? L("Compare 60 FPS scaling with VSync") : L("Compare 30 FPS pacing")
            if fast.isEnabled != allowFast || routeTest.title != testName {
                fast.isEnabled = allowFast;routeTest.title = testName
                if rate.hz == 60 {fast.state = .off}
                else if allowFast {
                    let enabled = (defaults.object(forKey:profileID+".fast") as? Bool) ?? false
                    fast.state = enabled ? .on:.off
                }
                syncOptions()
            }
        }
        let tag = benchmark ? (motionTestKind == .renderers ? "" : testingMotion ? legs[trialIndex].shortName+" " : testingRoute ? (trialIndex == 0 ? "4.3.1 " : "4.4.1 ") : "") + "Test \(trialIndex+1)/\(legs.count)   \(Int(trial.seconds))/\(Int(trialLength)) s" : s.pixel
        let detail = "P50 \(delay)   P95 \(p95.isEmpty ? "—" : p95)   GPU \(gpuTime.isEmpty ? "—" : gpuTime) ms   "+L("Drops")+" \(s.drops+s.skipped+s.busy)"
        if !hud.isHidden {
            hud.update(tag+"   ·   "+path,detail,sampledRoute.interpolates ? s.combinedIntervals:s.intervals,
                       rate:panelHz,fps:totalFPS)
        }
        if benchmark && (testCanvas != canvas || testFull != fullscreen || testSound != soundOn) {
            // Restart all legs when a user changes test conditions.
            testCanvas = canvas;testFull = fullscreen;testSound = soundOn
            trialIndex = 0;results.removeAll();completed.removeAll();nextTrial()
            testID = String(Int(Date().timeIntervalSince1970))
            return
        }
        if benchmark && visible {
            if stable && actualScaler == requested && sampledRoute == testRoute && testFailure.isEmpty &&
                (sampledRoute.interpolates || s.generated == 0) {
                trial.add(s,seconds:dt);stalled = 0
            } else {stalled += 1}
            if trial.seconds >= trialLength-0.05 || stalled >= 10 || !testFailure.isEmpty {
                let leg = legs[trialIndex]
                if trial.seconds >= trialLength-0.05 && testFailure.isEmpty {
                    completed.append(TrialResult(leg:leg,trial:trial))
                    let name = motionTestKind == .renderers ? TestLeg.names[leg.scaler]+" · " : ""
                    results.append(testingMotion ? name+trial.motionSummary(leg) : trial.summary(leg.description,details:testingRoute))
                } else {
                    let why = testFailure.isEmpty ? L("No stable measurement or unavailable mode.") : testFailure
                    results.append(leg.description+"   "+why)
                    if testingMotion {testFailure = why;finishTest(cancelled:false);return}
                }
                trialIndex += 1
                if trialIndex >= legs.count {finishTest(cancelled:false)} else {nextTrial()}
            }
        }
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    func draw(in view:MTKView) {
        if !window.occlusionState.contains(.visible) {sequence = MotionSequence(); _ = capture.take();return }
        // Acquire the drawable before selecting the newest video frame.
        let before = CACurrentMediaTime()
        render(view.currentDrawable,before:before)
    }
    func render(_ target:CAMetalDrawable?,before:Double) {
        let acquired = CACurrentMediaTime()
        let current:FramePair,older:FramePair?
        if route.interpolates {
            guard let next = generationInput(now:acquired) else {return}
            (current,older) = next
        } else {
            let (pair,epoch) = capture.take()
            guard let (frame,arrival) = pair else {return}
            current = FramePair(image:frame,arrival:arrival,epoch:epoch);older = nil
        }
        let frame = current.image,arrival = current.arrival,generation = current.epoch
        guard let drawable = target,let buffer = commands.makeCommandBuffer() else {
            capture.finished(generation,gpuMS:0,success:false);return
        }
        if older != nil && (direct == nil || ![3,4].contains(scaler.indexOfSelectedItem)) {
            endGeneration(L("Direct is unavailable."));return
        }
        if shotPending {exportFrame(frame)}
        let bounds = CGRect(x:0,y:0,width:drawable.texture.width,height:drawable.texture.height)
        let selected = scaler.indexOfSelectedItem
        let sourceRect = CGRect(x:0,y:0,width:CVPixelBufferGetWidth(frame),height:CVPixelBufferGetHeight(frame))
        var isDirect = false, isFX = false
        if (selected == 3 || selected == 4),let renderer = direct {
            func encodeImage(_ target:MTLTexture) -> Bool {
                if let older {
                    return motion?.encode(older.image,frame,renderer,sharp.floatValue,useDetail,buffer,target,
                                          refined:route == .generated) == true
                }
                return renderer.encode(frame,sharp.floatValue,buffer,target,adaptive:useDetail)
            }
            if selected == 4 && !window.inLiveResize,
               let size = FXSize(sourceRect,bounds),let pass = spatial.pass(size,direct:renderer),
               encodeImage(pass.source) {
                isFX = pass.upscale(buffer:buffer,target:drawable.texture)
                isDirect = isFX
            }
            if !isDirect {isDirect = encodeImage(drawable.texture)}
            if older != nil && !isDirect {endGeneration(L("Interpolation failed. Using the standard preview."));return}
        }
        if isDirect {
            actualScaler = isFX ? "Direct + FX" : "Direct"
        } else {
            let input = CIImage(cvPixelBuffer:frame)
            if selected == 2 && !window.inLiveResize,
               let size = FXSize(input.extent,bounds),let pass = spatial.pass(size) {
                isFX = pass.encode(image:input,sharp:sharp.doubleValue,context:context,buffer:buffer,target:drawable.texture,space:space)
            }
            if !isFX {
                let quality = selected != 1
                let picture = Picture.render(input,to:bounds,quality:quality,sharp:sharp.doubleValue)
                context.render(picture,to:drawable.texture,commandBuffer:buffer,bounds:bounds,colorSpace:space)
                actualScaler = TestLeg.names[quality ? 0 : 1]
            } else {actualScaler = "MetalFX"}
        }
        let fx = isFX, usedDirect = isDirect && !isFX, synthetic = older != nil && isDirect
        buffer.addCompletedHandler { [weak self] cmd in
            let success = cmd.status == .completed
            self?.capture.finished(generation,gpuMS:(cmd.gpuEndTime-cmd.gpuStartTime)*1000,success:success,synthetic:synthetic)
            if !success && synthetic {
                DispatchQueue.main.async {self?.endGeneration(L("GPU error. Using Direct."))}
                return
            }
            if !success && usedDirect {DispatchQueue.main.async {self?.direct = nil;self?.directStatus = "failed"}}
            if !success && fx {DispatchQueue.main.async {self?.spatial.disable()}}
        }
        let commit = CACurrentMediaTime()
        drawable.addPresentedHandler { [weak self] item in
            self?.capture.shown(generation,received:arrival,at:item.presentedTime,committed:commit,synthetic:synthetic)
        }
        if route == .timed, let goal = timedTarget(arrival:arrival,now:commit) {
            buffer.present(drawable,atTime:goal)
        } else {buffer.present(drawable)}
        buffer.commit()
        if synthetic {return}
        capture.timing(generation,arrival:arrival,before:before,acquired:acquired,commit:commit)
    }
}
let app = NSApplication.shared
let delegate = Preview()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
