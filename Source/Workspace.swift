import AppKit
import UniformTypeIdentifiers

extension Preview {
    @objc func showAbout() {
        NSApp.orderFrontStandardAboutPanel(options:[
            .applicationIcon:Design.icon,
            .applicationName:"CaptureView",
            .credits:NSAttributedString(string:L("Live USB video preview for Mac"),attributes:[.foregroundColor:NSColor.secondaryLabelColor])
        ])
    }

    @objc func importProfiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle,.propertyList]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = L("Choose your previous CaptureView app or its preferences file. You can choose which settings to import.")
        panel.beginSheetModal(for:window) { [weak self] response in
            guard let self,response == .OK,let url = panel.url else {return}
            var source = [String:Any]()
            if url.pathExtension == "app" {
                // Inspect metadata only. Never run or load code from the selected app.
                if let bundle = Bundle(url:url),
                   bundle.object(forInfoDictionaryKey:"CFBundleName") as? String == "CaptureView",
                   let identifier = bundle.bundleIdentifier,identifier != Bundle.main.bundleIdentifier {
                    source = self.defaults.persistentDomain(forName:identifier) ?? [:]
                }
            } else if let size = try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size < 1048576,
                      let data = try? Data(contentsOf:url),
                      let dict = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any] {
                source = dict
            }
            guard let domain = Bundle.main.bundleIdentifier else {return}
            let saved = self.defaults.persistentDomain(forName:domain) ?? [:]
            let incoming = ProfileImport.settings(source)
            let alert = NSAlert()
            if incoming.isEmpty {
                alert.messageText = L("No compatible settings found")
                alert.informativeText = L("Choose the previous app on the Mac where you used it.")
                alert.beginSheetModal(for:self.window);return
            }
            let missing = incoming.filter{saved[$0.key] == nil}
            alert.messageText = L("Import settings")
            alert.informativeText = L("Reopen CaptureView after importing. The previous app and its settings will stay unchanged.")
            if !missing.isEmpty {alert.addButton(withTitle:L("Add missing"))}
            alert.addButton(withTitle:L("Replace matching"))
            let cancel = alert.addButton(withTitle:L("Cancel"))
            cancel.keyEquivalent = "\u{1b}"
            alert.beginSheetModal(for:self.window) {result in
                let choice = result.rawValue-NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
                guard choice >= 0,choice < alert.buttons.count-1 else {return}
                let selected = choice == 0 && !missing.isEmpty ? missing:incoming
                for (key,value) in selected {self.defaults.set(value,forKey:key)}
            }
        }
    }

    // Only the chrome changes. The preview keeps the same renderer and input.
    var autoHideBars:Bool {fullscreen || cleanWindow.state == .on}
    @objc func toggleCleanWindow() {
        cleanWindow.state = cleanWindow.state == .on ? .off:.on
        applyBarLayout()
        if autoHideBars && measuring && cover.isHidden && !guide.popup.isShown {
            hide?.invalidate();top.isHidden = true;bottom.isHidden = true
        } else {reveal()}
    }
    func applyBarLayout() {
        topInset.constant = autoHideBars ? 0:64
        bottomInset.constant = autoHideBars ? 0:-36
    }
    func fitToolbar() {
        guard installed,let content = window.contentView else {return}
        let compact = content.bounds.width < 1130
        guard compact != compactTools else {return}
        compactTools = compact
        for button in [helpButton,testButton,optionsButton] {
            button.imagePosition = compact ? .imageOnly:.imageLeading
        }
        updateToolbar()
    }

    func displayReport(_ alert:NSAlert,heading:String,text:String,fullReport:String) {
        alert.icon = Design.icon
        alert.informativeText = heading
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true;scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let label = NSTextField(wrappingLabelWithString:text)
        label.isSelectable = true
        label.maximumNumberOfLines = 0
        label.font = .monospacedDigitSystemFont(ofSize:13,weight:.regular)
        let styled = NSMutableAttributedString(string:text,attributes:[.font:label.font!, .foregroundColor:NSColor.labelColor])
        let string = text as NSString
        var position = 0
        for part in text.components(separatedBy:"\n\n") {
            let count = (part as NSString).length
            if let line = part.firstIndex(of:"\n") {
                let length = (String(part[..<line]) as NSString).length
                if position+length <= string.length {
                    styled.addAttributes([.font:NSFont.systemFont(ofSize:14,weight:.semibold),.foregroundColor:Design.accent],range:NSRange(location:position,length:length))
                }
            }
            position += count+2
        }
        label.attributedStringValue = styled
        let width:CGFloat = 494
        label.preferredMaxLayoutWidth = width
        let height = ceil(styled.boundingRect(with:NSSize(width:width-8,height:5000),options:[.usesLineFragmentOrigin,.usesFontLeading]).height)+16
        label.frame = NSRect(x:0,y:0,width:width,height:height)
        let available = (window.screen?.visibleFrame.height ?? 720)-310
        scroll.frame = NSRect(x:0,y:0,width:width+22,height:min(height,max(140,min(400,available))))
        scroll.documentView = label
        label.scrollToVisible(NSRect(x:0,y:label.isFlipped ? 0:height-1,width:1,height:1))
        alert.accessoryView = scroll
        alert.addButton(withTitle:L("Done"))
        alert.addButton(withTitle:L("Copy report"))
        alert.addButton(withTitle:L("Open logs"))
        alert.beginSheetModal(for:window) { [weak self] action in
            if action == .alertSecondButtonReturn {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(fullReport,forType:.string)
            } else if action == .alertThirdButtonReturn {self?.logs()}
        }
    }
}
