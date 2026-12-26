import AppKit
import AVFoundation

extension Mode {
    func displayTitle(limited:Bool = false) -> String {
        GuideLabel.input(width:dimensions.width,height:dimensions.height,fps:fps,subtype:subtype,limited:limited)
    }
}

extension Preview {
    func commandItem(_ cmd:GuideCommand) -> NSMenuItem {
        switch cmd {
        case .preset:return preset
        case .adaptive:return adaptive
        case .vsync:return vsync
        case .generate:return generate
        case .pace:return pace
        case .fast:return fast
        case .awake:return keepAwake
        case .refresh:return refreshItem
        case .nv:return nv
        case .camera:return cameraAccess
        case .mic:return micAccess
        case .snapshot:return snapshot
        case .rendererTest:return compareRenderers
        case .motionTest:return compareFrames
        case .latencyTest:return lagTest
        case .scaleTest:return test
        case .routeTest:return routeTest
        case .overlay:return overlay
        case .analysis:return analysis
        case .logs:return logsItem
        }
    }

    @objc func openModes() {guide.show(.picture,anchor:modeButton)}
    @objc func openOptions() {guide.showLast(anchor:optionsButton)}
    @objc func openPlayback() {guide.show(.playback,anchor:optionsButton)}
    @objc func openDevice() {guide.show(.device,anchor:optionsButton)}
    @objc func openTests() {guide.show(.diagnostics,anchor:testButton)}
    @objc func openHelp() {guide.show(.help,anchor:helpButton)}
    @objc func testShortcut() {
        if benchmark {finishTest(cancelled:true);reveal()} else {openTests()}
    }

    @objc func selectLanguage(_ sender:NSMenuItem) {
        guard let code = sender.representedObject as? String,let choice = LanguageChoice(rawValue:code),
              choice != LanguageChoice.saved else {return}
        choice.save()
        for item in sender.menu?.items ?? [] {item.state = item === sender ? .on:.off}
        guard choice.resolved() != AppLanguage.code else {return}
        let alert = NSAlert()
        alert.messageText = L("Language selection saved")
        alert.informativeText = L("Reopen CaptureView to apply the language change. Your preview will stay active until you quit.")
        alert.beginSheetModal(for:window)
    }
    func installMenus() {
        let menu = NSMenu(), appMenu = NSMenu(), item = NSMenuItem()
        menu.addItem(item);item.submenu = appMenu
        appMenu.addItem(withTitle:L("About CaptureView"),action:#selector(showAbout),keyEquivalent:"").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:L("Import settings…"),action:#selector(importProfiles),keyEquivalent:"").target = self
        appMenu.addItem(withTitle:L("Settings…"),action:#selector(openOptions),keyEquivalent:",").target = self
        appMenu.addItem(withTitle:L("Full Screen"),action:#selector(toggle),keyEquivalent:"f").target = self
        cleanWindow.target = self;appMenu.addItem(cleanWindow)
        let language = NSMenu(title:"Language / Język")
        let languageItem = NSMenuItem(title:language.title,action:nil,keyEquivalent:"")
        languageItem.submenu = language
        appMenu.addItem(languageItem)
        for option in LanguageChoice.allCases {
            let item = language.addItem(withTitle:option.title,action:#selector(selectLanguage(_:)),keyEquivalent:"")
            item.target = self
            item.representedObject = option.rawValue
            item.state = option == LanguageChoice.saved ? .on : .off
        }
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:L("Quit CaptureView"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q").target = NSApp
        for (i,key) in zip([nv,analysis,overlay,vsync],["nv12","analysis","hud","sync42"]) {
            i.representedObject = key
            i.state = defaults.bool(forKey:key) ? .on : .off
        }
        for page in GuidePage.allCases {
            let group = NSMenuItem(title:page.name,action:nil,keyEquivalent:"")
            let sub = NSMenu(title:page.name)
            menu.addItem(group);group.submenu = sub;sub.autoenablesItems = false
            let action:Selector
            switch page {
            case .picture:action = #selector(openModes)
            case .playback:action = #selector(openPlayback)
            case .device:action = #selector(openDevice)
            case .diagnostics:action = #selector(openTests)
            case .help:action = #selector(openHelp)
            }
            let title = page == .help ? L("CaptureView Guide…") : page.title+"…"
            let key = page == .help ? "/" : page == .picture ? "2" : ""
            sub.addItem(withTitle:title,action:action,keyEquivalent:key).target = self
            if page != .help {sub.addItem(.separator())}
            for entry in page.entries {
                guard let cmd = entry.command else {continue}
                if [.awake,.camera,.snapshot,.overlay,.logs].contains(cmd) {sub.addItem(.separator())}
                let command = commandItem(cmd)
                command.target = self;command.toolTip = entry.body
                sub.addItem(command)
            }
        }
        NSApp.mainMenu = menu
    }

    func setFullLabel(_ active:Bool) {
        let label = active ? L("Exit Full Screen") : L("Full Screen")
        full.title = label;full.toolTip = label+" (⌘F)";full.setAccessibilityLabel(label)
        full.image = nil;full.imagePosition = .noImage
    }

    func buildToolbar() -> NSStackView {
        func setup(_ button:NSButton,_ action:Selector,_ symbol:String,_ hint:String) {
            button.target = self;button.action = action;button.bezelStyle = .rounded
            button.image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
            button.imagePosition = .imageLeading;button.toolTip = hint
            button.setAccessibilityLabel(button.title)
        }
        func block(_ label:NSView,_ control:NSView) -> NSStackView {
            let group = NSStackView(views:[label,control])
            group.orientation = .vertical;group.alignment = .leading;group.spacing = 2
            return group
        }
        func label(_ text:String) -> NSTextField {
            let field = NSTextField(labelWithString:text)
            field.font = .systemFont(ofSize:11,weight:.medium);field.textColor = Design.secondary
            return field
        }
        func rule() -> NSBox {
            let v = NSBox();v.boxType = .separator
            v.heightAnchor.constraint(equalToConstant:32).isActive = true
            v.widthAnchor.constraint(equalToConstant:1).isActive = true
            return v
        }
        let refresh = NSButton(title:L("Refresh card"),target:nil,action:nil)
        setup(refresh,#selector(self.refresh),"arrow.clockwise",L("Refresh USB card (⌘R)"))
        refresh.imagePosition = .imageOnly
        let source = NSStackView(views:[modes,refresh]);source.spacing = 3
        modes.font = .systemFont(ofSize:12)
        modes.setAccessibilityLabel(L("USB input"))
        setup(modeButton,#selector(openModes),"chevron.down",L("Choose picture mode (⌘2)"))
        modeButton.imagePosition = .imageTrailing
        modeButton.widthAnchor.constraint(equalToConstant:123).isActive = true
        sharpValue.font = .monospacedDigitSystemFont(ofSize:11,weight:.medium)
        sharpValue.textColor = Design.secondary
        sharp.trackFillColor = Design.accent;volume.trackFillColor = Design.accent
        sharp.setAccessibilityLabel(L("Sharpness"));volume.setAccessibilityLabel(L("Volume"))
        sound.controlSize = .small;sound.font = .systemFont(ofSize:11,weight:.medium)
        setup(optionsButton,#selector(openOptions),"slider.horizontal.3",L("Return to the last settings tab (⌘,)"))
        setup(testButton,#selector(testShortcut),"waveform.path.ecg",L("Tests and statistics"))
        setup(helpButton,#selector(openHelp),"questionmark.circle",L("Preview setup and help (⌘/)"))
        optionsButton.contentTintColor = Design.accent
        full.bezelStyle = .rounded;setFullLabel(false)
        full.widthAnchor.constraint(equalToConstant:116).isActive = true
        let space = NSView()
        space.setContentHuggingPriority(.init(1),for:.horizontal)
        let bar = NSStackView(views:[block(label(L("USB input")),source),rule(),block(label(L("Picture mode")),modeButton),
            block(sharpValue,sharp),rule(),block(sound,volume),space,optionsButton,testButton,helpButton,full])
        bar.alignment = .centerY;bar.spacing = 7
        return bar
    }
    func updateToolbar() {
        if modeButton.title != requested || modeButton.toolTip == nil {
            modeButton.title = requested
            modeButton.setAccessibilityLabel(L("Picture mode, ")+requested)
            modeButton.toolTip = GuidePage.picture.entries.first{$0.index == scaler.indexOfSelectedItem}?.body
        }
        let value = L("Sharpness")+"  \(Int((sharp.doubleValue*100).rounded()))%"
        if sharpValue.stringValue != value {sharpValue.stringValue = value}
        let title = benchmark ? L("Stop") : L("Tests")
        let icon = benchmark ? "stop.circle.fill":"waveform.path.ecg"
        if testButton.title != title {
            testButton.image = NSImage(systemSymbolName:icon,accessibilityDescription:title)
            testButton.contentTintColor = benchmark ? .systemOrange:nil
        }
        if testButton.title != title {
            testButton.title = title;testButton.setAccessibilityLabel(title)
            testButton.toolTip = benchmark ? L("Stop the test and restore settings") : L("Tests and statistics")
        }
    }
}
