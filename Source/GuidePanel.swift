import AppKit
import AVFoundation

private final class PageBody:NSView {
    override var isFlipped:Bool {true}
}

final class GuidePanel:NSViewController,NSPopoverDelegate {
    unowned let owner:Preview
    let popup = NSPopover()
    private let tabs = NSSegmentedControl(labels:GuidePage.allCases.map{$0.name},trackingMode:.selectOne,target:nil,action:nil)
    private let scrolling = NSScrollView()
    private let pageTitle = NSTextField(labelWithString:"")
    private let caption = NSTextField(labelWithString:"")
    private let footer = NSTextField(labelWithString:"")
    private var page:GuidePage = .picture
    private var lastRows:[Row] = []
    private var displayed:[GuideEntry] = []
    private let width:CGFloat = 570
    private let search = NSSearchField()
    private var query = ""
    private var scrollOffsets = [GuidePage:CGFloat]()
    private struct Row:Equatable {
        var title:String
        var hint = ""
        var key = ""
        var action = ""
        var enabled = true
        var selected = false
    }
    init(_ owner:Preview) {
        self.owner = owner
        super.init(nibName:nil,bundle:nil)
        popup.behavior = .transient;popup.delegate = self
        popup.contentViewController = self
    }
    required init?(coder:NSCoder) {fatalError()}
    override func loadView() {
        let root = NSView(frame:NSRect(x:0,y:0,width:width,height:600))
        root.appearance = NSAppearance(named:.darkAqua)
        Design.style(root,background:Design.surface)
        view = root
        search.placeholderString = L("Search all tabs")
        search.setAccessibilityLabel(L("Search all tabs"))
        search.sendsSearchStringImmediately = true
        search.sendsWholeSearchString = false
        search.target = self;search.action = #selector(filterChanged)
        pageTitle.lineBreakMode = .byTruncatingTail
        tabs.target = self;tabs.action = #selector(switchPage)
        tabs.segmentStyle = .rounded;tabs.segmentDistribution = .fillEqually
        tabs.setAccessibilityLabel(L("Settings and help sections"))
        pageTitle.font = .systemFont(ofSize:19,weight:.bold)
        caption.font = .systemFont(ofSize:12);caption.textColor = Design.secondary
        footer.font = .systemFont(ofSize:12,weight:.medium);footer.textColor = Design.accent
        footer.lineBreakMode = .byTruncatingTail
        let close = NSButton(title:L("Done"),target:self,action:#selector(dismissGuide))
        close.bezelStyle = .rounded
        scrolling.drawsBackground = false;scrolling.hasVerticalScroller = true
        scrolling.autohidesScrollers = true;scrolling.borderType = .noBorder
        let divider = NSBox();divider.boxType = .separator
        for v in [tabs,pageTitle,caption,scrolling,footer,close,divider,search] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false;root.addSubview(v)
        }
        NSLayoutConstraint.activate([
            tabs.topAnchor.constraint(equalTo:root.topAnchor,constant:15),
            tabs.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:16),
            tabs.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),
            pageTitle.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:21),
            pageTitle.topAnchor.constraint(equalTo:tabs.bottomAnchor,constant:15),
            search.centerYAnchor.constraint(equalTo:pageTitle.centerYAnchor),
            search.trailingAnchor.constraint(equalTo:tabs.trailingAnchor),
            search.widthAnchor.constraint(equalToConstant:202),
            pageTitle.trailingAnchor.constraint(lessThanOrEqualTo:search.leadingAnchor,constant:-10),
            caption.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),
            caption.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-18),
            caption.topAnchor.constraint(equalTo:pageTitle.bottomAnchor,constant:4),
            scrolling.leadingAnchor.constraint(equalTo:root.leadingAnchor),
            scrolling.trailingAnchor.constraint(equalTo:root.trailingAnchor),
            scrolling.topAnchor.constraint(equalTo:caption.bottomAnchor,constant:11),
            scrolling.bottomAnchor.constraint(equalTo:divider.topAnchor),
            divider.heightAnchor.constraint(equalToConstant:1),
            divider.leadingAnchor.constraint(equalTo:root.leadingAnchor),divider.trailingAnchor.constraint(equalTo:root.trailingAnchor),
            divider.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-48),
            close.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),
            close.centerYAnchor.constraint(equalTo:root.bottomAnchor,constant:-24),
            footer.centerYAnchor.constraint(equalTo:close.centerYAnchor),
            footer.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),
            footer.trailingAnchor.constraint(lessThanOrEqualTo:close.leadingAnchor,constant:-12)
        ])
    }
    func showLast(anchor:NSView) {
        show(.restored(owner.defaults.string(forKey:"guidePage48")),anchor:anchor)
    }
    private func rememberScroll() {
        if query.isEmpty && !displayed.isEmpty {scrollOffsets[page] = scrolling.contentView.bounds.origin.y}
    }
    @objc private func filterChanged() {
        let value = search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard value != query else {return}
        rememberScroll()
        query = value;refresh(force:true)
    }
    private func selectPage(_ section:GuidePage) {
        if popup.isShown {rememberScroll()}
        query = "";search.stringValue = ""
        page = section
        tabs.selectedSegment = section.rawValue
        owner.defaults.set(String(describing:section),forKey:"guidePage48")
        refresh(force:true)
    }
    func show(_ section:GuidePage,anchor:NSView) {
        owner.reveal();owner.hide?.invalidate()
        _ = view
        let height = max(335,min(CGFloat(632),(owner.window.screen?.visibleFrame.height ?? 760)-148))
        popup.contentSize = NSSize(width:width,height:height)
        selectPage(section)
        if !popup.isShown {popup.show(relativeTo:anchor.bounds,of:anchor,preferredEdge:.minY)}
    }
    func popoverDidClose(_ notification:Notification) {rememberScroll();owner.reveal()}
    @objc func dismissGuide() {popup.performClose(nil)}
    @objc func switchPage() {
        selectPage(GuidePage(rawValue:tabs.selectedSegment) ?? .picture)
    }
    private func describe(_ entry:GuideEntry) -> Row {
        var r = Row(title:entry.title,action:entry.button ?? "")
        let app = owner
        if let i = entry.index {
            r.selected = app.scaler.indexOfSelectedItem == i
            r.enabled = !app.benchmark && app.scaler.item(at:i)?.isEnabled == true
            if !r.enabled {r.hint = app.benchmark ? L("Test in progress.") : L("This mode is currently unavailable on this GPU.")}
            else if [3,4].contains(i) && app.measuring && app.lastPixel != "NV12" {
                r.hint = L("Enable NV12 in Card and refresh the card (⌘R).")
            } else if [2,4].contains(i) && app.measuring && app.choices.indices.contains(app.modes.indexOfSelectedItem) {
                let d = app.choices[app.modes.indexOfSelectedItem].dimensions
                let source = CGRect(x:0,y:0,width:Int(d.width),height:Int(d.height))
                if FXSize(source,CGRect(origin:.zero,size:app.screen.drawableSize)) == nil {
                    r.hint = L("Enlarge the window to use MetalFX.")
                }
            }
            if r.selected {r.action = L("Selected");r.enabled = false}
            return r
        }
        guard let command = entry.command else {return r}
        let item = app.commandItem(command)
        r.enabled = item.isEnabled
        r.selected = item.state == .on
        r.key = item.keyEquivalent.isEmpty ? "" : "⌘"+item.keyEquivalent.uppercased()
        if app.benchmark && (!r.enabled || command.startsTest || command == .pace) {
            r.hint = L("Locked during testing.");r.enabled = false;return r
        }
        if command == .camera || command == .mic {
            let video = command == .camera
            let status = video ? Consent.video.status:Consent.audio.status
            r.action = status == .authorized ? L("Granted") : status == .denied ? L("Ask again…") : L("Allow…")
            r.enabled = !app.permissionBusy && status != .authorized
            if status == .restricted {r.enabled = false;r.hint = L("Access restricted by macOS.")}
        }
        if command.startsTest || [.snapshot,.preset].contains(command) {
            if !app.measuring || !app.modes.isEnabled || !app.cover.isHidden {
                r.enabled = false;r.hint = L("Wait for a live preview from the card.")
            } else if command.startsTest && app.rate.hz == 0 {r.enabled = false;r.hint = L("Measuring the input frame rate.")}
            else if command.startsTest && !command.needsMotion && app.generate.state == .on {
                r.enabled = false;r.hint = L("Turn off frame generation in Motion first.")
            } else if command == .preset && (app.direct == nil || !app.choices.contains(where:{$0.preferred})) {
                r.enabled = false;r.hint = L("This setting is unavailable on the current card or Mac.")
            }
        }
        if command == .routeTest && r.enabled {
            if app.rate.hz == 60 {r.enabled = false;r.hint = L("At 60 FPS use the picture modes test with VSync.")}
            else if !(59...61).contains(app.refreshHz) {r.enabled = false;r.hint = L("Requires a 60 Hz display.")}
        }
        if (command.startsTest || command == .snapshot) && (app.shotBusy || app.shotPending) {
            r.enabled = false;r.hint = L("Saving a frame.")
        }
        if (command == .generate || command.needsMotion) && r.enabled {
            if app.buildingMotion {r.enabled = false;r.hint = L("Checking GPU support…")}
            else if !app.canGenerate && !(command == .generate && r.selected) {
                r.enabled = false
                if !app.measuring || app.rate.hz == 0 {r.hint = L("Wait for the card’s FPS measurement.")}
                else if app.rate.hz != 30 {r.hint = L("Choose a 30 FPS input. The card is already delivering 60 FPS.")}
                else if !(59...61).contains(app.refreshHz) {r.hint = L("Set the display to 60 Hz.")}
                else if !app.usingSync {r.hint = L("Enable VSync in Motion.")}
                else if app.lastPixel != "NV12" {r.hint = L("Enable NV12 in Card, then refresh (⌘R).")}
                else {r.hint = L("Choose Direct or Direct + FX in Picture.")}
            }
        }
        if command == .rendererTest && r.enabled && !app.canCompareRenderers {
            r.enabled = false
            r.hint = app.spatial.available ? L("Enlarge the preview or enter full screen to use MetalFX.") : L("MetalFX is unavailable on this Mac.")
        }
        if command == .adaptive && (app.profileID != "video44.1280x720" || app.scaler.indexOfSelectedItem != 3) {
            r.hint = L("Available in Direct at 1280 × 720.")
        }
        if command == .pace || command == .fast {
            if app.rate.hz != 30 {r.hint = L("Applies to 30 FPS input.")}
            else if app.generate.state == .on {r.hint = L("Paused during frame generation.")}
            else if !app.usingSync || !(59...61).contains(app.refreshHz) {r.hint = L("Requires VSync and a 60 Hz display.")}
            else if command == .fast && app.pace.state != .on {r.hint = L("Enable even pacing first.")}
            else if command == .fast && r.selected && app.fallback {r.hint = L("Uneven motion detected. Temporarily using standard 30 FPS pacing.")}
        }
        if command == .nv {
            if !app.modes.isEnabled {r.enabled = false;r.hint = L("Wait for the card to connect.")}
            else if app.pendingPixelChange {r.hint = L("Currently using ")+app.lastPixel+L(". Refresh the card to apply your change.")}
            else if r.selected && app.lastPixel == "BGRA" {r.hint = L("The card supplied BGRA. Try another input mode.")}
        }
        return r
    }
    func refresh(force:Bool = false) {
        guard force || popup.isShown else {return}
        let app = owner
        let current = app.actualScaler == "—" ? app.requested:app.actualScaler
        footer.stringValue = app.measuring && app.cover.isHidden ? L("On screen   ·   ")+current+"   ·   "+app.lastPixel+(app.usingSync ? "   ·   VSync":"") : L("Preview inactive")
        let entries = query.isEmpty ? page.entries : GuidePage.find(query)
        let rows = entries.map(describe)
        guard force || rows != lastRows else {return}
        pageTitle.stringValue = page.title
        caption.stringValue = [
            L("Choose how the picture scales to fit the window."),
            L("Start with VSync. Other options depend on the input signal."),
            L("Refresh the connection and check macOS permissions."),
            L("Test in full screen and move the camera in the game."),
            L("Choose your gaming settings and learn what the numbers mean.")
        ][page.rawValue]
        if !query.isEmpty {
            pageTitle.stringValue = L("Search results")+"  ·  "+String(rows.count)
            caption.stringValue = rows.isEmpty ? L("No matches. Try a shorter search or clear the field.") : L("Results from all tabs. Clear the field to return.")
        }
        displayed = entries;lastRows = rows
        let oldY = force ? (query.isEmpty ? scrollOffsets[page] ?? 0 : 0) : scrolling.contentView.bounds.origin.y
        let body = PageBody(frame:NSRect(x:0,y:0,width:width-18,height:1))
        var y:CGFloat = 4
        if app.benchmark && (page == .diagnostics || !query.isEmpty) {
            let stop = NSButton(title:L("Stop current test"),target:self,action:#selector(stopTest))
            stop.bezelStyle = .rounded;stop.frame = NSRect(x:16,y:y,width:210,height:32);body.addSubview(stop);y += 40
        }
        for (i,row) in rows.enumerated() {
            if query.isEmpty,let cmd = entries[i].command {
                let section:[GuideCommand:String] = [.preset:L("Additional settings"),.overlay:L("Diagnostics"),.camera:L("macOS permissions"),.snapshot:L("Screenshot")]
                if let title = section[cmd] {
                    let label = NSTextField(labelWithString:title)
                    label.frame = NSRect(x:21,y:y+8,width:460,height:19)
                    label.font = .systemFont(ofSize:13,weight:.semibold)
                    label.textColor = .secondaryLabelColor
                    body.addSubview(label);y += 34
                }
            }
            let h = addRow(entries[i],row,i,y,body)
            y += h+5
        }
        body.frame.size.height = y+8
        scrolling.documentView = body
        scrolling.contentView.scroll(to:NSPoint(x:0,y:max(0,min(oldY,y-scrolling.contentSize.height))))
        scrolling.reflectScrolledClipView(scrolling.contentView)
    }
    @objc func stopTest() {dismissGuide();if owner.benchmark {owner.finishTest(cancelled:true)}}
    @objc func useEntry(_ control:NSControl) {
        guard displayed.indices.contains(control.tag) else {return}
        let entry = displayed[control.tag]
        guard describe(entry).enabled else {refresh(force:true);return}
        if let i = entry.index {
            owner.scaler.selectItem(at:i);owner.pictureChanged();refresh()
            return
        }
        guard let command = entry.command else {return}
        let item = owner.commandItem(command)
        if command.closesPanel {dismissGuide()}
        if let selector = item.action {NSApp.sendAction(selector,to:owner,from:item)}
        refresh()
    }
    private func addRow(_ entry:GuideEntry,_ row:Row,_ index:Int,_ y:CGFloat,_ body:NSView) -> CGFloat {
        let w = body.frame.width-22
        let selected = entry.index != nil && row.selected
        let slot:CGFloat = entry.button != nil ? 110:entry.command != nil ? 85:0
        let textW = w-24-slot
        let tile = PageBody(frame:NSRect(x:14,y:y,width:w,height:1))
        tile.wantsLayer = true;tile.layer?.cornerRadius = 12;tile.layer?.cornerCurve = .continuous
        tile.layer?.backgroundColor = (selected ? Design.accent.withAlphaComponent(0.13) : NSColor.white.withAlphaComponent(0.046)).cgColor
        if selected {tile.layer?.borderWidth = 1;tile.layer?.borderColor = Design.accent.withAlphaComponent(0.4).cgColor}
        body.addSubview(tile)
        var offset:CGFloat = 10
        func line(_ value:String,_ font:NSFont,_ color:NSColor,_ width:CGFloat) {
            let label = NSTextField(wrappingLabelWithString:value)
            label.font = font;label.textColor = color;label.maximumNumberOfLines = 0
            label.preferredMaxLayoutWidth = width;label.lineBreakMode = .byWordWrapping
            let measured = (value as NSString).boundingRect(with:NSSize(width:width-5,height:1000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font])
            let h = ceil(measured.height)+2
            label.frame = NSRect(x:12,y:offset,width:width,height:h)
            tile.addSubview(label);offset += h+3
        }
        line(row.title,.systemFont(ofSize:13,weight:.semibold),selected ? Design.accent:.labelColor,textW)
        line(entry.body,.systemFont(ofSize:12.5),Design.secondary,textW)
        if !row.hint.isEmpty {line(row.hint,.systemFont(ofSize:12,weight:.medium),.systemOrange,textW)}
        let height = offset+6
        tile.frame.size.height = height
        let control:NSControl
        if entry.button != nil {
            let button = NSButton(title:row.action,target:self,action:#selector(useEntry(_:)))
            button.bezelStyle = .rounded;button.controlSize = .regular
            button.frame = NSRect(x:w-116,y:(height-30)/2-(row.key.isEmpty ? 0:7),width:108,height:30)
            control = button
        } else if entry.command != nil {
            let toggle = NSSwitch();toggle.state = row.selected ? .on:.off
            toggle.target = self;toggle.action = #selector(useEntry(_:));toggle.sizeToFit()
            toggle.setFrameOrigin(NSPoint(x:w-15-toggle.frame.width,y:(height-toggle.frame.height)/2-(row.key.isEmpty ? 0:8)))
            control = toggle
        } else {return height}
        control.tag = index;control.isEnabled = row.enabled
        control.setAccessibilityLabel(row.title);control.toolTip = row.hint.isEmpty ? entry.body:row.hint
        tile.addSubview(control)
        if !row.key.isEmpty {
            let key = NSTextField(labelWithString:row.key)
            key.font = .monospacedSystemFont(ofSize:11,weight:.medium)
            key.alignment = .center;key.textColor = .secondaryLabelColor
            key.frame = NSRect(x:control.frame.midX-27,y:control.frame.maxY,width:54,height:16)
            tile.addSubview(key)
        }
        return height
    }
}
