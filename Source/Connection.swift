import AppKit
import AVFoundation
import QuartzCore

extension Preview {
    func installConnectionUI() {
        let icon = NSImageView(image:Design.icon)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant:94).isActive = true
        icon.heightAnchor.constraint(equalToConstant:94).isActive = true
        let title = NSTextField(labelWithString:"CaptureView")
        title.font = .systemFont(ofSize:26,weight:.bold)
        note.font = .systemFont(ofSize:14);note.textColor = Design.secondary
        note.alignment = .center
        let again = NSButton(title:L("Refresh card"),target:self,action:#selector(refresh))
        let allow = NSButton(title:L("Camera access"),target:self,action:#selector(askCamera))
        let mic = NSButton(title:L("Microphone access"),target:self,action:#selector(askMic))
        let buttons = NSStackView(views:[again,allow,mic]);buttons.spacing = 12
        again.contentTintColor = Design.accent
        let panel = NSStackView(views:[icon,title,note,buttons]);panel.orientation = .vertical
        panel.setCustomSpacing(4,after:icon)
        panel.spacing = 17;panel.alignment = .centerX
        panel.translatesAutoresizingMaskIntoConstraints = false
        cover.translatesAutoresizingMaskIntoConstraints = false
        Design.style(cover,background:Design.canvas)
        cover.addSubview(panel)
        window.contentView!.addSubview(cover,positioned:.above,relativeTo:screen)
        NSLayoutConstraint.activate([
            cover.topAnchor.constraint(equalTo:screen.topAnchor),cover.bottomAnchor.constraint(equalTo:screen.bottomAnchor),
            cover.leadingAnchor.constraint(equalTo:screen.leadingAnchor),cover.trailingAnchor.constraint(equalTo:screen.trailingAnchor),
            panel.centerXAnchor.constraint(equalTo:cover.centerXAnchor),panel.centerYAnchor.constraint(equalTo:cover.centerYAnchor),
            note.widthAnchor.constraint(equalToConstant:620)])
        keepAwake.state = defaults.bool(forKey:"keepAwake431") ? .on:.off
        pace.state = defaults.bool(forKey:"pace43") ? .on:.off
        updateConsentLabels()
        let center = NotificationCenter.default
        for name in [AVCaptureDevice.wasConnectedNotification,AVCaptureDevice.wasDisconnectedNotification] {
            center.addObserver(self,selector:#selector(changedDevice(_:)),name:name,object:nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(woke),name:NSWorkspace.didWakeNotification,object:nil)
    }
    func updateConsentLabels() {
        cameraAccess.title = L("Camera • ") + Consent.video.label
        micAccess.title = L("Microphone • ") + Consent.audio.label
        syncOptions()
    }
    @objc func toggleAwake() {
        keepAwake.state = keepAwake.state == .on ? .off:.on
        defaults.set(keepAwake.state == .on,forKey:"keepAwake431")
        updateConsentLabels()
        updateAwake()
    }
    func updateAwake() {
        let visible = window.isVisible && !window.isMiniaturized && !NSApp.isHidden && window.occlusionState.contains(.visible)
        displayHold.update(enabled:keepAwake.state == .on, visible:visible, streaming:measuring && freshVideo && cover.isHidden)
    }
    func stopAwake() {
        freshVideo = false
        displayHold.end()
    }
    func explain(_ text:String) {
        stopAwake()
        note.stringValue = text;status.stringValue = text;stats.stringValue = ""
        cover.isHidden = false;hud.isHidden = true;guide.refresh()
        reveal()
    }
    @objc func askCamera() {access(.video,explicit:true)}
    @objc func askMic() {access(.audio,explicit:true)}
    @objc func refresh() {
        recovery = Recovery()
        if Consent.video.status == .authorized {scan()} else {askCamera()}
    }
    func access(_ key:Consent,explicit:Bool) {
        guard !permissionBusy else {return}
        if key == .audio && !explicit && Consent.audio.status != .authorized {return}
        switch key.status {
        case .authorized:
            if key == .video {scan()} else if !soundOn {startAudio(quiet:!explicit)}
        case .notDetermined:
            permissionBusy = true
            AVCaptureDevice.requestAccess(for:key.media) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else {return}
                    self.permissionBusy = false;self.updateConsentLabels()
                    if granted {self.access(key,explicit:explicit)}
                    else {self.missing(key)}
                }
            }
        case .denied:
            missing(key)
            guard explicit else {return}
            let alert = NSAlert()
            alert.messageText = key.title + L(" • ask again?")
            alert.informativeText = L("macOS saved your decision to deny access. CaptureView can reset this permission for this app and ask again. macOS may close the app. Other permissions will stay unchanged.")
            alert.addButton(withTitle:L("Ask Again"))
            alert.addButton(withTitle:L("Settings"))
            alert.addButton(withTitle:L("Cancel"))
            alert.beginSheetModal(for:window) { [weak self] response in
                guard let self else {return}
                if response == .alertSecondButtonReturn {self.goSettings(key);return}
                guard response == .alertFirstButtonReturn else {return}
                self.permissionBusy = true
                key.resetDeniedDecision { [weak self] _ in
                    guard let self else {return}
                    self.permissionBusy = false;self.updateConsentLabels()
                    if key.status == .notDetermined || key.status == .authorized {self.access(key,explicit:true)}
                    else {self.permissionFallback(key)}
                }
            }
        default:
            missing(key)
            if explicit {permissionFallback(key)}
        }
    }
    func goSettings(_ key:Consent) {
        waitingFor = key;key.showSettings()
    }
    func permissionFallback(_ key:Consent) {
        let alert = NSAlert()
        alert.messageText = L("macOS did not show a permission prompt")
        alert.informativeText = L("Open the “")+key.title+L("” pane and check access for CaptureView. The app will check again when you return.")
        alert.addButton(withTitle:L("Open Settings"));alert.addButton(withTitle:L("Close"))
        alert.beginSheetModal(for:window) { [weak self] result in
            if result == .alertFirstButtonReturn {self?.goSettings(key)}
        }
    }
    func missing(_ key:Consent) {
        if key == .audio {
            stopSound()
            sound.toolTip = L("Click Sound or choose Card → Microphone to request access.")
        } else {
            if benchmark {finishTest(cancelled:true)}
            measuring = false;modes.isEnabled = false;stopSound();stopPacing()
            capture.disconnect()
            explain(L("To preview USB Video, click “Camera access” and allow access."))
        }
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        guard installed,!permissionBusy else {return}
        updateConsentLabels()
        if let key = waitingFor {
            waitingFor = nil
            if key.status == .authorized {access(key,explicit:true);return}
        }
        if Consent.video.status != .authorized && measuring {missing(.video)}
        if Consent.audio.status != .authorized && soundOn {missing(.audio)}
        if !measuring && !opening && Consent.video.status == .authorized {scan()}
    }
    func stopSound() {
        soundGeneration += 1;audio.stop();soundOn = false;sound.state = .off
        sound.isEnabled = true;volume.isEnabled = false
    }
    func startAudio(quiet:Bool) {
        guard sound.isEnabled,!soundOn else {return}
        soundGeneration += 1
        let generation = soundGeneration
        sound.isEnabled = false
        audio.start(volume:volume.floatValue) { [weak self] problem in
            guard let self,generation == self.soundGeneration else {return}
            self.sound.isEnabled = true;self.soundOn = problem == nil
            self.sound.state = self.soundOn ? .on:.off;self.volume.isEnabled = self.soundOn
            if self.soundOn {
                self.defaults.set(true,forKey:"audio")
                self.sound.toolTip = L("USB Digital Audio monitoring")
            } else if let problem {
                self.sound.toolTip = problem
                if !quiet {
                    let alert = NSAlert();alert.messageText = L("No audio from the card")
                    alert.informativeText = problem
                    alert.beginSheetModal(for:self.window)
                }
            }
        }
    }
    func scan() {
        guard Consent.video.status == .authorized else {missing(.video);return}
        pendingScan?.cancel();pendingScan = nil
        if benchmark {finishTest(cancelled:true)}
        opening = true;measuring = false;stopPacing();stopSound()
        modes.isEnabled = false;choices.removeAll();modes.removeAllItems()
        explain(L("Looking for a USB Video card…"))
        capture.prepare { [weak self] list in
            guard let self else {return}
            self.choices = list
            self.modes.addItems(withTitles:list.map{$0.displayTitle()})
            let saved = self.defaults.string(forKey:"mode")
            let index = list.firstIndex(where:{$0.name == saved}) ?? list.firstIndex(where:{$0.preferred && $0.subtype == "420v"}) ?? list.firstIndex(where:{$0.preferred}) ?? 0
            self.modes.selectItem(at:index);self.modes.isEnabled = true
            self.note.stringValue = L("Starting preview…")
            self.start()
        }
    }
    func scheduleScan() {
        pendingScan?.cancel()
        let job = DispatchWorkItem { [weak self] in
            guard let self,Consent.video.status == .authorized else {return}
            self.recovery = Recovery(); self.scan()
        }
        pendingScan = job
        DispatchQueue.main.asyncAfter(deadline:.now()+0.85,execute:job)
    }
    @objc func woke() {DispatchQueue.main.async {self.scheduleScan()}}
    @objc func changedDevice(_ notification:Notification) {
        guard let device = notification.object as? AVCaptureDevice else {return}
        let connected = notification.name == AVCaptureDevice.wasConnectedNotification
        DispatchQueue.main.async {
            if device.localizedName.localizedCaseInsensitiveContains("USB Video") && (device.hasMediaType(.video) || device.deviceType == .external) {
                if connected {self.scheduleScan()}
                else {
                    self.pendingScan?.cancel()
                    if self.benchmark {self.finishTest(cancelled:true)}
                    self.opening = false;self.measuring = false;self.modes.isEnabled = false
                    self.capture.disconnect();self.stopSound();self.stopPacing()
                    self.explain(L("Card disconnected. Reconnect it or click “Refresh card”."))
                }
            } else if device.hasMediaType(.audio) && CardAudio.matches(device.localizedName) {
                if !connected {self.stopSound()}
                else if self.measuring && self.defaults.bool(forKey:"audio") {self.access(.audio,explicit:false)}
            }
        }
    }
    @objc func togglePacing() {
        guard !benchmark else {return}
        pace.state = pace.state == .on ? .off:.on
        defaults.set(pace.state == .on,forKey:"pace43")
        if pace.state == .off && !route.interpolates {stopPacing()}
        updateConsentLabels();settle = 2
    }
    @objc func tick(_ sender:CADisplayLink) {
        guard sender === link else {return}
        lastTick = CACurrentMediaTime()
        if route == .reference {
            if sequence.pending != nil || capture.hasFrame {screen.draw()}
            return
        }
        let period = sender.duration > 0.016 && sender.duration < 0.0175 ? sender.duration : 1.0/60
        let age = capture.newestArrival.map {lastTick - $0}
        if cadence.due(target:sender.targetTimestamp,period:period,age:age) {screen.draw()}
    }
}
