import Cocoa

// Position is a fraction of the available travel, measured from the top left.
struct HUDPlacement {
    static let size = CGSize(width:385,height:116)
    var fraction = CGPoint.zero
    func travel(in canvas:CGSize) -> CGSize {
        CGSize(width:max(0,canvas.width-Self.size.width-32),height:max(0,canvas.height-Self.size.height-124))
    }
    func origin(in canvas:CGSize) -> CGPoint {
        let span = travel(in:canvas)
        return CGPoint(x:16+fraction.x*span.width,y:76+fraction.y*span.height)
    }
    init(x:CGFloat = 0,y:CGFloat = 0) {
        fraction = CGPoint(x:x.isFinite ? min(1,max(0,x)):0,y:y.isFinite ? min(1,max(0,y)):0)
    }
    init(origin:CGPoint,in canvas:CGSize) {
        let span = HUDPlacement().travel(in:canvas)
        self.init(x:span.width > 0 ? (origin.x-16)/span.width:0,y:span.height > 0 ? (origin.y-76)/span.height:0)
    }
}

final class PerformanceView:NSView {
    private var dragStart:(CGPoint,CGPoint)?
    private var leftEdge:NSLayoutConstraint!, topEdge:NSLayoutConstraint!
    private var position = HUDPlacement()
    private var storage:UserDefaults?
    func install(in parent:NSView,defaults:UserDefaults) {
        storage = defaults
        position = HUDPlacement(x:defaults.double(forKey:"hudX48"),y:defaults.double(forKey:"hudY48"))
        translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(self)
        leftEdge = leadingAnchor.constraint(equalTo:parent.leadingAnchor)
        topEdge = topAnchor.constraint(equalTo:parent.topAnchor)
        NSLayoutConstraint.activate([widthAnchor.constraint(equalToConstant:HUDPlacement.size.width),
            heightAnchor.constraint(equalToConstant:HUDPlacement.size.height),leftEdge,topEdge])
        toolTip = L("Drag the overlay to move it. Double-click to return it to the top left.")
        reposition()
    }
    func reposition() {
        guard let parent = superview,leftEdge != nil else {return}
        let origin = position.origin(in:parent.bounds.size)
        leftEdge.constant = origin.x;topEdge.constant = origin.y
    }
    private func persist() {
        storage?.set(Double(position.fraction.x),forKey:"hudX48")
        storage?.set(Double(position.fraction.y),forKey:"hudY48")
    }
    private let title = NSTextField(labelWithString:L("CaptureView    /    Waiting for video"))
    private let info = NSTextField(labelWithString:"")
    private let fpsValue = NSTextField(labelWithString:"— FPS")
    private var history = FrameHistory()
    override init(frame:NSRect) {
        super.init(frame:frame)
        Design.style(self,background:Design.canvas.withAlphaComponent(0.94),border:true)
        layer?.cornerRadius = 12
        for label in [title,info,fpsValue] {
            label.lineBreakMode = .byTruncatingTail
            label.font = NSFont.monospacedDigitSystemFont(ofSize:12,weight:.medium)
            label.textColor = .white
            addSubview(label)
        }
        fpsValue.font = .monospacedDigitSystemFont(ofSize:16,weight:.bold)
        fpsValue.frame = NSRect(x:284,y:84,width:87,height:23)
        fpsValue.alignment = .right;fpsValue.textColor = Design.accent
        title.frame = NSRect(x:14,y:86,width:266,height:18)
        title.font = .systemFont(ofSize:12,weight:.semibold)
        info.frame = NSRect(x:14,y:64,width:357,height:19)
        info.font = .monospacedDigitSystemFont(ofSize:11.5,weight:.medium)
        info.textColor = Design.secondary
    }
    required init?(coder:NSCoder) {fatalError()}
    override func hitTest(_ point:NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }
    override var mouseDownCanMoveWindow:Bool {false}
    override func resetCursorRects() {addCursorRect(bounds,cursor:.openHand)}
    override func mouseDown(with event:NSEvent) {
        if event.clickCount == 2 {
            dragStart = nil;position = HUDPlacement();reposition();persist()
            return
        }
        dragStart = (event.locationInWindow,CGPoint(x:leftEdge.constant,y:topEdge.constant))
    }
    override func mouseDragged(with event:NSEvent) {
        guard let (pointer,initial) = dragStart,let parent = superview else {return}
        let now = event.locationInWindow
        let target = CGPoint(x:initial.x+now.x-pointer.x,y:initial.y+pointer.y-now.y)
        position = HUDPlacement(origin:target,in:parent.bounds.size)
        reposition()
    }
    override func mouseUp(with event:NSEvent) {
        if dragStart != nil {persist();dragStart = nil}
    }
    func update(_ name:String,_ text:String,_ intervals:[Double],rate:Int,fps:Double) {
        title.stringValue = name;info.stringValue = text
        title.toolTip = name;info.toolTip = text
        fpsValue.stringValue = String(format:"%.1f FPS",fps)
        history.append(intervals,rate:rate)
        needsDisplay = true
    }
    func reset() {history = FrameHistory();fpsValue.stringValue = "— FPS";needsDisplay = true}
    override func draw(_ dirtyRect:NSRect) {
        let points = history.times
        let w = bounds.width-28
        for ms in [16.67,33.33] {
            NSColor.white.withAlphaComponent(0.18).setFill()
            NSRect(x:14,y:11+ms*0.88,width:w,height:1).fill()
        }
        for (i,t) in points.enumerated() {
            (history.isLong(t) ? NSColor.systemOrange : Design.accent).setFill()
            NSRect(x:14+Double(120-points.count+i)*w/120,y:11,width:2,height:max(1,min(48,t*0.88))).fill()
        }
    }
}

struct Trial {
    var seconds = 0.0, frames = 0, inputs = 0, drops = 0
    var delays = [Double](), gpu = [Double](), intervals = [Double]()
    var failures = 0
    var extra = 0,displayGaps = [Double](),synthCost = [Double]()
    var outputRate:Double {seconds > 0 ? Double(frames+extra)/seconds:0}
    func motionSummary(_ leg:TestLeg) -> String {
        let expected = leg.path?.interpolates == true ? 60:30
        let hitches = displayGaps.filter{FrameGap.long($0,hz:expected)}.count
        let delay = number(percentile(delays,0.5))+" / "+number(percentile(delays,0.95))
        let gpuLine = extra == 0 ? "" : " • GPU "+number(percentile(synthCost,0.5))+" ms"
        return leg.shortName+"   "+number(outputRate)+L(" FPS\nLatency P50 / P95   ")+delay+L(" ms\nInterval P95   ")+number(percentile(displayGaps,0.95))+L(" ms • Long ")+String(hitches)+L("\nDropped ")+String(drops)+L(" • Added ")+String(extra)+gpuLine
    }
    mutating func add(_ s:Sample,seconds dt:Double) {
        extra += s.generated;displayGaps += s.combinedIntervals;synthCost += s.generationGPU
        seconds += dt; frames += s.presented; inputs += s.received
        drops += s.skipped+s.busy+s.drops
        delays += s.latency; gpu += s.gpu; intervals += s.intervals; failures += s.failures
    }
    var eligible: Bool {
        guard seconds >= 9.95, inputs > 0, delays.count >= Int(Double(frames)*0.95),
              !delays.isEmpty,failures == 0 else {return false}
        let inputFPS = Double(inputs)/seconds
        let ratio = Double(frames)/Double(inputs)
        return ratio >= 0.99 && inputFPS >= 24 && Double(drops)/Double(inputs) <= 0.01
    }
    var interval95: Double? {percentile(intervals,0.95)}
    var longIntervals:Int {
        guard inputs > 0 else {return 0}
        let hz = Int((Double(inputs)/seconds).rounded())
        return intervals.filter{FrameGap.long($0,hz:hz)}.count
    }
    func summary(_ name:String,details:Bool = false) -> String {
        guard seconds > 0 else {return name+L("   No measurement")}
        let fps = String(format:"%.1f → %.1f FPS",Double(inputs)/seconds,Double(frames)/seconds)
        let med = number(percentile(delays,0.5)), high = number(percentile(delays,0.95))
        let detail = details ? "   •   P99  \(number(percentile(intervals,0.99))) ms   •   "+L("Long intervals")+"  \(longIntervals)" : ""
        return "\(name)   \(fps)\n"+L("App latency P50 / P95")+"   \(med) / \(high) ms    •    GPU   \(number(percentile(gpu,0.5))) ms    •    "+L("Dropped")+"   \(drops)\n"+L("Interval P95")+"   \(number(interval95)) ms" + detail
    }
}

struct TestLeg {
    let scaler:Int
    let doubleBuffer:Bool
    let sync:Bool
    var path:Route? = nil
    static func compareRoutes(scaler:Int,hz:Int) -> [TestLeg] {
        let routes:[Route] = hz == 30 ? [.legacy,.timed] : [.direct]
        return routes.map {TestLeg(scaler:scaler,doubleBuffer:false,sync:true,path:$0)}
    }
    static func motionPlan(scaler:Int) -> [TestLeg] {
        [Route.legacy,.reference,.generated].map{TestLeg(scaler:scaler,doubleBuffer:false,sync:true,path:$0)}
    }
    var shortName:String {
        switch path {
        case .reference:return L("Frame generation 4.5")
        case .generated:return L("Frame generation 4.6")
        case .legacy:return L("No frame generation")
        default:return Self.names[scaler]
        }
    }
    var description:String {
        let name = Self.names[scaler]
        if path?.interpolates == true {return name+" · "+shortName}
        if let path {return name + (path == .legacy || path == .direct ? " · 4.3.1" : " · 4.4.1")}
        return name + (sync ? (doubleBuffer ? L(" · 2 buffers") : L(" · 3 buffers")) : L(" · VSync off"))
    }
    static let names = ["Lanczos",L("Fast"),"MetalFX","Direct","Direct + FX"]
    static func plan(latency:Bool,fx:Bool,direct:Bool,quick:Bool,sync:Bool) -> [TestLeg] {
        let choices = (direct ? [3] : []) + (direct && fx ? [4] : []) + [0] + (fx ? [2] : []) + (latency ? [] : [1])
        return choices.map {TestLeg(scaler:$0,doubleBuffer:false,sync:latency || sync)}
    }
}

struct TrialResult {
    let leg:TestLeg
    let trial:Trial
    var stable:Bool {
        guard trial.eligible,leg.sync,let gap = trial.interval95 else {return false}
        let hz = Int((Double(trial.inputs)/trial.seconds).rounded())
        return !FrameGap.long(gap,hz:hz)
    }
    static func motionGuidance(_ rows:[TrialResult]) -> String {
        guard rows.map({$0.leg.path}) == [Route.legacy,.reference,.generated],
              rows.allSatisfy({$0.trial.seconds >= 19.95 && $0.trial.eligible && !$0.trial.displayGaps.isEmpty}),
              rows[0].trial.extra == 0,rows[1].trial.extra > 0,rows[2].trial.extra > 0,
              let prev = percentile(rows[1].trial.delays,0.50),
              let current = percentile(rows[2].trial.delays,0.50)
        else {return L("Incomplete comparison or too many dropped source frames.")}
        let diff = rows[2].trial.outputRate-rows[1].trial.outputRate
        return String(format:L("4.6 vs 4.5   %+.2f FPS • %+.2f ms P50"),diff,current-prev)
    }
    static func guidance(_ rows:[TrialResult]) -> String {
        if rows.contains(where:{$0.leg.path != nil}) && rows.count != 2 {
            return L("Could not measure both variants. Repeat the test.")
        }
        guard let fastest = rows.map({ $0.trial.seconds > 0 ? Double($0.trial.inputs)/$0.trial.seconds : 0 }).max() else {return L("No results.")}
        let qualified = rows.filter { r in
            r.trial.eligible && Double(r.trial.inputs)/r.trial.seconds >= 0.98*fastest
        }
        let steady = qualified.filter{$0.stable}
        if steady.count == 2, steady.allSatisfy({$0.leg.path != nil}),
           let a = percentile(steady[0].trial.delays,0.95),let b = percentile(steady[1].trial.delays,0.95) {
            let first = steady[0].trial,second = steady[1].trial
            let gapDelta = Double(first.longIntervals)/Double(first.inputs) - Double(second.longIntervals)/Double(second.inputs)
            let smoother = gapDelta < 0 ? 0:1
            let quicker = a < b ? 0:1
            let delayDelta = abs(a-b)
            if delayDelta < 1 && abs(gapDelta) < 0.01 {
                return L("Both variants are stable. P95 differs by less than 1 ms.")
            }
            if abs(gapDelta) >= 0.01 && delayDelta < 1 {
                return L("P95 differs by less than 1 ms. Fewer long intervals with ") + steady[smoother].leg.description + "."
            }
            var verdict = L("P95 latency is lower by ") + number(delayDelta) + L(" ms with ") + steady[quicker].leg.description + "."
            if smoother != quicker && abs(gapDelta) > 0.0001 {
                verdict += L(" Fewer long intervals with ") + steady[smoother].leg.description + "."
            }
            return verdict
        }
        let best = steady.min {
            (percentile($0.trial.delays,0.95) ?? .infinity) < (percentile($1.trial.delays,0.95) ?? .infinity)
        }
        guard let best else {return L("No stable mode with VSync. Kept the previous settings.")}
        return L("Lowest P95 among stable modes with VSync — ") + best.leg.description + "."
    }
}

enum MotionBenchmark {
    case none, versions, renderers
    var duration:Double {
        switch self {case .none:return 10;case .versions:return 20;case .renderers:return 15}
    }
    // Both renderers occupy the same mean position in the run.
    static var rendererPlan:[TestLeg] {
        [3,4,4,3].map{TestLeg(scaler:$0,doubleBuffer:false,sync:true,path:.generated)}
    }

    static func report(_ rows:[TrialResult]) -> String {
        let incomplete = L("Incomplete data or too many drops. Repeat the test in full screen.")
        guard rows.map({$0.leg.scaler}) == rendererPlan.map({$0.scaler}),
              rows.allSatisfy({ row in
                  let t = row.trial
                  return row.leg.path == .generated && row.leg.sync && t.eligible &&
                      t.seconds >= MotionBenchmark.renderers.duration-0.05 &&
                      t.extra > 0 && t.displayGaps.count >= Int(Double(t.frames+t.extra)*0.95)
              }) else {return incomplete}
        var lines = [String]()
        for index in [3,4] {
            let pair = rows.filter{$0.leg.scaler == index}.map{$0.trial}
            let duration = pair.reduce(0.0){$0+$1.seconds}
            let frames = pair.reduce(0){$0+$1.frames+$1.extra}
            let gaps = pair.flatMap{$0.displayGaps}
            let long = gaps.filter{FrameGap.long($0,hz:60)}.count
            let delays = pair.flatMap{$0.delays}
            let heading = TestLeg.names[index]+"   "+number(Double(frames)/duration)+" FPS"
            let tail = number(percentile(delays,0.5))+" / "+number(percentile(delays,0.95))
            let frequency = number(1000*Double(long)/Double(gaps.count))
            lines.append(heading+L("\nLatency P50 / P95   ")+tail+L(" ms\nLong intervals per 1,000   ")+frequency)
        }
        return lines.joined(separator:"\n\n")+L("\n\nFewer long intervals mean smoother motion. For similar results, choose the lower P95.")
    }
}
