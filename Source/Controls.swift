import AppKit
import CoreImage
import UniformTypeIdentifiers

extension Preview {
    var preferredScaler:Int {
        (defaults.object(forKey:profileID+".scaler") as? Int) ?? defaults.integer(forKey:"scaler42")
    }
    var useDetail:Bool {
        !(benchmark && motionTestKind == .renderers) && adaptive.state == .on && scaler.indexOfSelectedItem == 3 && profileID == "video44.1280x720"
    }
    func loadProfile(_ mode:Mode) {
        profileID = "video44.\(mode.dimensions.width)x\(mode.dimensions.height)"
        let selected = preferredScaler
        if TestLeg.names.indices.contains(selected),scaler.item(at:selected)?.isEnabled == true {
            scaler.selectItem(at:selected)
        } else {scaler.selectItem(at:0)}
        sharp.doubleValue = (defaults.object(forKey:profileID+".sharp") as? Double) ?? defaults.double(forKey:"sharp")
        adaptive.state = defaults.bool(forKey:"detail44") ? .on:.off
        let enabled = (defaults.object(forKey:profileID+".fast") as? Bool) ?? false
        fast.state = enabled ? .on:.off
        if defaults.object(forKey:profileID+".sharp") == nil {
            defaults.set(sharp.doubleValue,forKey:profileID+".sharp")
            defaults.set(selected,forKey:profileID+".scaler")
        }
        syncOptions()
    }
    func saveProfile() {
        guard !profileID.isEmpty,!benchmark else {return}
        defaults.set(sharp.doubleValue,forKey:profileID+".sharp")
        defaults.set(scaler.indexOfSelectedItem,forKey:profileID+".scaler")
    }
    func updateRateLabel(_ mode:Mode) {
        guard let item = modes.selectedItem else {return}
        let limited = rate.limited(mode.fps)
        let title = mode.displayTitle(limited:limited)
        if item.title != title && rate.hz != 0 {item.title = title}
        modes.toolTip = limited ? L("The card advertises 60 FPS and currently delivers about 30 FPS. Press ⌘1 for 720p60.") : mode.name
    }
    @objc func toggleDetail() {
        guard !benchmark else {return}
        adaptive.state = adaptive.state == .on ? .off:.on
        defaults.set(adaptive.state == .on,forKey:"detail44")
        settle = 2;syncOptions();reveal()
    }
    @objc func saveFrame() {
        guard !benchmark,measuring,!shotBusy,!shotPending,cover.isHidden else {return}
        shotPending = true
    }
    // Pull one frame only on demand. Finish conversion before opening the panel
    // so the capture pool isn't held for the duration of a save dialog.
    func exportFrame(_ frame:CVPixelBuffer) {
        shotPending = false;shotBusy = true
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let data = FramePNG.encode(frame)
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                guard let data else {
                    self.shotBusy = false
                    let alert = NSAlert();alert.messageText = L("Could not create a PNG image.")
                    alert.beginSheetModal(for:self.window);return
                }
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.png]
                panel.nameFieldStringValue = "CaptureView-\(Int(Date().timeIntervalSince1970)).png"
                panel.beginSheetModal(for:self.window) { response in
                    self.shotBusy = false
                    guard response == .OK,let url = panel.url else {return}
                    do {try data.write(to:url,options:.atomic)}
                    catch {NSAlert(error:error).beginSheetModal(for:self.window)}
                }
            }
        }
    }
}
