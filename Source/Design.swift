import AppKit

enum Design {
    static let canvas = NSColor(srgbRed:0.035,green:0.068,blue:0.112,alpha:1)
    static let surface = NSColor(srgbRed:0.064,green:0.103,blue:0.153,alpha:1)
    static let accent = NSColor(srgbRed:0.22,green:0.94,blue:0.83,alpha:1)
    static let secondary = NSColor(srgbRed:0.69,green:0.76,blue:0.83,alpha:1)
    static let stroke = NSColor.white.withAlphaComponent(0.10)
    static var icon:NSImage {NSApp.applicationIconImage}
    static func style(_ view:NSView,background:NSColor,border:Bool = false) {
        view.wantsLayer = true
        view.layer?.backgroundColor = background.cgColor
        if border {
            view.layer?.borderWidth = 1
            view.layer?.borderColor = stroke.cgColor
        }
    }
}

struct FrameHistory {
    private(set) var times = [Double]()
    private(set) var hz = 0
    mutating func append(_ samples:[Double],rate:Int) {
        if rate != hz {times.removeAll();hz = rate}
        times = Array((times + samples.filter{$0.isFinite && $0 > 0}).suffix(120))
    }
    func isLong(_ interval:Double) -> Bool {FrameGap.long(interval,hz:hz)}
}

// Keep selected UI settings only. Never copy system keys, permissions or file locations.
enum ProfileImport {
    static func settings(_ source:[String:Any]) -> [String:Any] {
        let flags = ["analysis","audio","detail44","hud","nv12","sync42","keepAwake431","pace43"]
        var result = [String:Any]()
        for (key,value) in source {
            let profile = key.range(of:"^video44[.][0-9]{2,5}x[0-9]{2,5}[.](sharp|fast|scaler)$",options:.regularExpression) != nil
            if flags.contains(key) || (profile && key.hasSuffix(".fast")) {
                if let b = value as? Bool {result[key] = b}
            } else if ["hudX48","hudY48","sharp","volume"].contains(key) || (profile && key.hasSuffix(".sharp")) {
                if let n = value as? NSNumber, (0...1).contains(n.doubleValue) {result[key] = n.doubleValue}
            } else if key == "scaler42" || (profile && key.hasSuffix(".scaler")) {
                if let i = value as? Int,TestLeg.names.indices.contains(i) {result[key] = i}
            } else if key == "mode",let name = value as? String,name.count <= 100,name.contains("FPS") {
                result[key] = name
            } else if key == "guidePage48",let page = value as? String,
                      GuidePage.allCases.contains(where:{String(describing:$0) == page}) {
                result[key] = page
            } else if key == "captureView.language",let code = value as? String,LanguageChoice(rawValue:code) != nil {
                result[key] = code
            }
        }
        return result
    }
}
