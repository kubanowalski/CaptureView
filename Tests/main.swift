import MetalFX
setbuf(stdout,nil)
import Foundation
import CoreVideo
import CoreImage
import AVFoundation
func frame(_ v:UInt8,_ w:Int=1280) -> CVPixelBuffer {
    var result:CVPixelBuffer?
    precondition(CVPixelBufferCreate(nil,w,720,kCVPixelFormatType_32BGRA,nil,&result)==0)
    let f = result!
    CVPixelBufferLockBaseAddress(f,[])
    memset(CVPixelBufferGetBaseAddress(f)!,Int32(v),CVPixelBufferGetBytesPerRow(f)*720)
    CVPixelBufferUnlockBaseAddress(f,[])
    return f
}
func testScreenAwake() {
    var starts = 0, ends = 0
    do {
        let hold = ScreenAwake(acquire:{starts += 1;return 123},release:{id in
            precondition(id == 123);ends += 1
        })
        for (enabled,visible,streaming) in [(false,true,true),(true,false,true),(true,true,false)] {
            hold.update(enabled:enabled,visible:visible,streaming:streaming)
            precondition(!hold.active && starts == ends)
            for _ in 0..<3 {hold.update(enabled:true,visible:true,streaming:true)}
            precondition(hold.active && !hold.failed && starts == ends+1)
            hold.update(enabled:enabled,visible:visible,streaming:streaming)
            hold.end()
            precondition(!hold.active && starts == ends)
        }
        hold.update(enabled:true,visible:true,streaming:true)
    }
    precondition(starts == 4 && ends == 4)
    let failure = ScreenAwake(acquire:{nil},release:{_ in preconditionFailure()})
    failure.update(enabled:true,visible:true,streaming:true)
    precondition(failure.failed && !failure.active)
    failure.end()
    precondition(!failure.failed)
    print("Display assertion lifecycle passed")
}
testScreenAwake()
let cmp = FrameComparison()
let a = frame(33),b = frame(33),c = frame(34),d = frame(110)
precondition(cmp.compare(a) == .first)
precondition(cmp.compare(b) == .identical)
precondition(cmp.compare(c) == .similar)
precondition(cmp.compare(d) == .changed)
precondition(cmp.compare(frame(40,1920)) == .first)
cmp.reset()
var sample = Sample()
let start = CFAbsoluteTimeGetCurrent()
for i in 0..<600 {sample.record(cmp.compare((i/2)%2 == 0 ? a:d),gap:1/60)}
precondition(sample.exact == 300 && sample.changed == 299 && sample.similar == 0)
print("600 frames, 300 exact repeats, mean comparison (ms)",(CFAbsoluteTimeGetCurrent()-start)*1000/600)
precondition(CardAudio.matches("USB Digital Audio") && !CardAudio.matches("MacBook Air Microphone"))
let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let m = Metrics(path:folder)
precondition(m.ready)
m.write(Array(repeating:"0",count:66));m.flush()
let file = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)[0]
let lines = try String(contentsOf:file,encoding:.utf8).split(separator:"\n")
precondition(lines.count == 2 && lines.allSatisfy{$0.split(separator:",").count == 66})
try FileManager.default.removeItem(at:folder)
print("Audio name filter and CSV passed")
fflush(stdout)
let ctx = CIContext()
let red = CIImage(color:CIColor(red:1,green:0,blue:0)).cropped(to:CGRect(x:0,y:0,width:1280,height:720))
var control = [UInt8](repeating:0,count:4)
ctx.render(red,toBitmap:&control,rowBytes:4,bounds:CGRect(x:100,y:100,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
let available = control[0] > 240 && control[3] > 240
for quality in [true,false] {
    for size in [(1920,1080),(2560,1664),(800,600),(1280,720)] {
        let bounds = CGRect(x:0,y:0,width:size.0,height:size.1)
        let result = Picture.render(red,to:bounds,quality:quality,sharp:0.35)
        precondition(result.extent == bounds)
        func redAt(_ y:Int)->UInt8 {
            var bytes = [UInt8](repeating:0,count:4)
            ctx.render(result,toBitmap:&bytes,rowBytes:4,bounds:CGRect(x:size.0/2,y:y,width:1,height:1),format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
            return bytes[0]
        }
        let edge = (size.1 - size.0*9/16)/2
        let (_,rect,offset) = Picture.layout(red.extent,bounds)
        let fitted = rect.applying(offset)
        precondition(abs(fitted.minY-CGFloat(edge)) < 1 && fitted.minX == 0 && fitted.width == bounds.width)
        precondition(abs(fitted.width/fitted.height - 16.0/9) < 0.00001)
        if !available {continue}
        precondition(redAt(size.1/2) > 240 && redAt(edge+3) > 240)
        if edge > 5 {precondition(redAt(edge-4) < 10)}
    }
}
print("Geometry passed for 4 sizes with both filter graphs")
print(available ? "Rendered pixels passed" : "SKIP: Core Image cannot render the unfiltered reference here")

func nv12(_ luma:UInt8,_ chroma:UInt8) -> CVPixelBuffer {
    var f:CVPixelBuffer?
    let attrs:CFDictionary? = nil
    precondition(CVPixelBufferCreate(nil,1280,720,kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,attrs,&f)==kCVReturnSuccess)
    let result = f!
    CVPixelBufferLockBaseAddress(result,[])
    for plane in 0..<2 {
        memset(CVPixelBufferGetBaseAddressOfPlane(result,plane)!,Int32(plane == 0 ? luma:chroma),
            CVPixelBufferGetHeightOfPlane(result,plane)*CVPixelBufferGetBytesPerRowOfPlane(result,plane))
    }
    CVPixelBufferUnlockBaseAddress(result,[])
    return result
}
let base = nv12(50,128)
cmp.reset()
precondition(cmp.compare(base) == .first)
precondition(cmp.compare(nv12(50,128)) == .identical)
precondition(cmp.compare(nv12(51,128)) == .similar)
precondition(cmp.compare(nv12(51,186)) == .changed)
precondition(cmp.compare(nv12(180,186)) == .changed)
precondition(cmp.compare(a) == .first)
print("NV12 Y, UV, identical, near match and format change passed")
let times = (1...100).reversed().map{Double($0)}
precondition(percentile(times,0.5) == 50 && percentile(times,0.95) == 95 && percentile([],0.95) == nil)
precondition(number(1.256) == "1.26" && number(nil).isEmpty)
let capture = Capture()
capture.shown(0,received:0.98,at:1.0)
capture.shown(0,received:1,at:1.0167)
capture.shown(1,received:1.5,at:2.0)
capture.finished(0,gpuMS:2,success:true)
capture.busy(0)
let snap = capture.report()
precondition(snap.presented == 2 && snap.busy == 1 && snap.gpu == [2] && snap.intervals.count == 1)
precondition(number(snap.latency.first) == "20.00" && number(snap.intervals.first) == "16.70")
precondition(capture.report().presented == 0)
var trial = Trial()
for _ in 0..<10 {trial.add(snap,seconds:1)}
precondition(trial.seconds == 10 && trial.frames == 20 && trial.drops == 10)
print("P50, P95, display intervals, generations and trial totals passed")
let ext = CGRect(x:0,y:0,width:1280,height:720)
let target = CGRect(x:0,y:0,width:3360,height:2100)
let fit = FXSize(ext,target)!
precondition(fit.outW == 3360 && fit.outH == 1890)
precondition(FXSize(target,ext) == nil && FXSize(ext,ext) == nil)
print("MetalFX geometry and fallback sizes passed")
let samples:[[UInt8]] = [[255,255,255,255],[0,0,255,255],[0,255,0,255],[255,0,0,255]]
let rect = CGRect(x:7,y:21,width:1280,height:720)
let corners = [CGPoint(x:327,y:561),CGPoint(x:967,y:561),CGPoint(x:327,y:201),CGPoint(x:967,y:201)]
for test in FXOrientation.allCases {
    let markers = test.pattern.map { FXOrientation.classify(samples[$0]) }
    let fix = FXOrientation.detect(markers)!
    precondition(fix == test)
    let matrix = fix.transform(rect)
    precondition(rect.applying(matrix) == rect)
    for i in 0..<4 {
        let mapped = corners[markers[i]].applying(matrix)
        precondition(mapped == corners[i])
    }
}
precondition(FXOrientation.detect([0,0,0,0]) == nil)
precondition(FXOrientation.detect([3,1,2,0]) == nil)
precondition(FXOrientation.classify([0,0,0,0]) == -1)
print("All four orientation cases and invalid test patterns passed")
if let gpu = MTLCreateSystemDefaultDevice(), MTLFXSpatialScalerDescriptor.supportsDevice(gpu) {
    let queue = gpu.makeCommandQueue()!
    let metal = CIContext(mtlCommandQueue:queue)
    for bounds in [CGRect(x:0,y:0,width:1920,height:1080),target] {
        let config = FXSize(ext,bounds)!
        guard let fx = SpatialPass(device:gpu,size:config) else {print("Unsupported FX output",bounds);continue}
        precondition(fx.probe(gpu))
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:Int(bounds.width),height:Int(bounds.height),mipmapped:false)
        desc.usage = [.renderTarget,.shaderRead,.shaderWrite]
        desc.storageMode = .shared
        let texture = gpu.makeTexture(descriptor:desc)!
        let command = queue.makeCommandBuffer()!
        precondition(fx.encode(image:CIImage(cvPixelBuffer:nv12(190,128)),sharp:0.35,context:metal,buffer:command,target:texture,space:CGColorSpace(name:CGColorSpace.sRGB)!))
        command.commit();command.waitUntilCompleted()
        precondition(command.status == .completed)
        func pixel(_ y:Int)->UInt8 {
            var bytes = [UInt8](repeating:0,count:4)
            texture.getBytes(&bytes,bytesPerRow:4,from:MTLRegionMake2D(500,y,1,1),mipmapLevel:0)
            return bytes[1]
        }
        precondition(pixel(500)>100)
        if bounds.height > 2000 {precondition(pixel(25)<5)}
        print("MetalFX output tested",bounds)
    }
} else {print("SKIP: MetalFX device unavailable")}

let plan = TestLeg.plan(latency:true,fx:true,direct:true,quick:false,sync:true)
precondition(plan.map{$0.scaler} == [3,4,0,2])
for canFX in [true,false] {
    for canDirect in [true,false] {
        let steps = TestLeg.plan(latency:true,fx:canFX,direct:canDirect,quick:true,sync:false)
        precondition(steps.allSatisfy{$0.sync && !$0.doubleBuffer})
        precondition(steps.contains(where:{$0.scaler==4}) == (canFX && canDirect))
    }
}
let regular = TestLeg.plan(latency:false,fx:true,direct:true,quick:true,sync:true)
precondition(regular.count == 5 && regular.allSatisfy{$0.sync && !$0.doubleBuffer})
capture.timing(0,arrival:1,before:1.002,acquired:1.004,commit:1.005)
capture.shown(0,received:1,at:1.026,committed:1.005)
let part = capture.report()
precondition(number(part.delivery.first) == "4.00" && number(part.drawable.first) == "2.00")
precondition(number(part.encoding.first) == "1.00" && number(part.submitted.first) == "21.00")
let co = Direct.coefficients(base)!
precondition(abs(co.0-0.2126)<0.0001)
CVBufferSetAttachment(base,kCVImageBufferYCbCrMatrixKey,kCVImageBufferYCbCrMatrix_ITU_R_601_4,.shouldPropagate)
precondition(abs(Direct.coefficients(base)!.0-0.299)<0.0001)
let simulations = [37.8,60,59.7,30,60]
let records = plan.enumerated().map { index,leg -> TrialResult in
    var run = Trial()
    run.seconds = 10;run.inputs = 600;run.frames = Int(simulations[index]*10)
    run.intervals = [index == 1 ? 33.33 : 16.67]
    run.delays = Array(repeating:[9.0,33.0,25.0,12.0,10.0][index],count:run.frames)
    return TrialResult(leg:leg,trial:run)
}
precondition(TrialResult.guidance(records).contains(AppLanguage.code == "pl" ? "Lanczos · 3 bufory" : "Lanczos · 3 buffers"))
precondition(TrialResult.guidance([records[0],records[1]]).contains(AppLanguage.code == "pl" ? "Brak stabilnego" : "No stable mode"))
print("Timing, NV12 matrices, synchronized plan and frame-loss rejection passed")
if let dev = MTLCreateSystemDefaultDevice() {
    let direct = Direct(dev)!
    precondition(direct.probe())
    if MTLFXSpatialScalerDescriptor.supportsDevice(dev),let fx = SpatialPass(device:dev,size:fit) {
        precondition(direct.probe(fx:fx))
    }
    print("Direct NV12 shader and orientation passed")
} else {print("SKIP: Metal unavailable, runtime probe required")}

// Pure decision tests only. Never invoke tccutil or request real permissions.
for key in Consent.allCases {
    let own = "com.kubanowalski.CaptureView"
    precondition(key.resetArguments(status:.denied,bundle:own) == ["reset",key.service,own])
    precondition(key.resetArguments(status:.denied,bundle:nil) == nil)
    precondition(key.resetArguments(status:.denied,bundle:"com.other.application") == nil)
    for status:AVAuthorizationStatus in [.notDetermined,.authorized,.restricted] {
        precondition(key.resetArguments(status:status,bundle:own) == nil)
    }
}
var recovery = Recovery()
for _ in 0..<20 {precondition(!recovery.shouldRetry(frames:0,visible:false))}
var retries = 0
for _ in 0..<60 {if recovery.shouldRetry(frames:0,visible:true) {retries += 1}}
precondition(retries == 2)
precondition(!recovery.shouldRetry(frames:30,visible:true) && recovery.attempts == 0)
print("Permission scope and recovery limit passed")
var pacer = Cadence()
for _ in 0..<3 {pacer.update(enabled:true,sync:true,mean:16.667,frames:60,refresh:60)}
precondition(!pacer.active)
for _ in 0..<2 {pacer.update(enabled:true,sync:true,mean:33.33,frames:30,refresh:60)}
precondition(pacer.active)
for hz in [59.94,60.0] {
    var rendered = [Int]()
    var test = Cadence()
    for _ in 0..<2 {test.update(enabled:true,sync:true,mean:33.333,frames:30,refresh:60)}
    for tick in 0..<3600 {
        let jitter = tick%2 == 0 ? 0.00015 : -0.00015
        if test.due(target:1+Double(tick)/hz+jitter,period:1.0/hz,age:0.008) {rendered.append(tick)}
    }
    print(hz,rendered.count)
    precondition((1798...1803).contains(rendered.count))
}
for (enabled,sync,mean,refresh) in [(true,false,33.3,60),(false,true,33.3,60),(true,true,20.0,60),(true,true,33.3,120),(true,true,40.0,60)] {
    pacer.update(enabled:enabled,sync:sync,mean:mean,frames:30,refresh:refresh)
    precondition(!pacer.active)
}
print("30 FPS cadence, VSync and bypass tests passed")

var jitter = Cadence()
for _ in 0..<2 {jitter.update(enabled:true,sync:true,mean:33.33,frames:30,refresh:60)}
var arrival = 0, delivered = 0
var lastFrame = -1
for tick in 0..<600 {
    let now = Double(tick)/60
    let time = Double(arrival)/30 + (arrival%2 == 0 ? -0.001:0.001)
    if jitter.due(target:now+1.0/60,period:1.0/60,age:now >= time ? now-time : nil) {
        precondition(tick-lastFrame == 2)
        lastFrame = tick; arrival += 1; delivered += 1
    }
}
precondition(delivered == 300)
print("300 frames with alternating USB jitter passed")

// Measured input rate, display path selection and A/B isolation.
var detected = InputRate()
detected.observe(meanMS:33.35,frames:30)
precondition(detected.hz == 0)
detected.observe(meanMS:33.32,frames:30)
precondition(detected.limited(59.94) && !detected.limited(30))
detected.observe(meanMS:16.68,frames:60)
precondition(detected.hz == 30)
detected.observe(meanMS:16.64,frames:60)
precondition(detected.hz == 60 && !detected.limited(60))
detected.observe(meanMS:0,frames:0)
precondition(detected.hz == 0)
for hz in [30] {
    let ab = TestLeg.compareRoutes(scaler:3,hz:hz)
    precondition(ab.count == 2 && ab.allSatisfy{$0.scaler == 3 && $0.sync})
    for i in 0...1 {
        let path = Route.select(hz:hz,refresh:60,sync:true,pace:true,optimized:i==1,visible:true)
        precondition(path == ab[i].path)
        for (rate,sync,visible) in [(120,true,true),(60,false,true),(60,true,false)] {
            precondition(Route.select(hz:hz,refresh:rate,sync:sync,pace:true,optimized:i==1,visible:visible) == .direct)
        }
    }
}
precondition(Route.select(hz:30,refresh:60,sync:true,pace:false,optimized:true,visible:true) == .direct)
print("Input rate, 60 → 30 detection and A/B route selection passed")
var protection = TimingGuard()
var poor = Sample()
poor.received = 60;poor.presented = 53;poor.skipped = 7
for i in 1...3 {precondition(protection.unstable(poor,seconds:1,hz:60) == (i == 3))}
poor.presented = 60;poor.skipped = 0
precondition(!protection.unstable(poor,seconds:1,hz:60))
poor.presented = 0
precondition(protection.unstable(poor,seconds:1,hz:60))
print("Automatic fallback on sustained frame loss and stalls passed")
for refresh in [59.94,60.0] {
    var timer = PresentationClock()
    let period = 1.0/refresh
    var prev = 0.0, scheduled = 0
    for i in 0..<1800 {
        let base = 100.0 + Double(i)*2*period
        let arrival = base + (i%2 == 0 ? 0.0015:-0.0015)
        let now = arrival + 0.0007
        let actual = base + 1.5*period
        let feedback = i%13 == 0 ? 0:prev
        if let goal = timer.target(arrival:arrival,now:now,shown:feedback,period:period) {
            precondition(goal > now && goal-arrival < 2.35*period)
            precondition(goal <= actual && goal > actual-period)
            scheduled += 1
        }
        prev = actual
    }
    precondition(scheduled == 1799)
    precondition(timer.target(arrival:200,now:200.001,shown:prev,period:period) == nil)
    precondition(timer.target(arrival:200.033,now:200.1,shown:200.02,period:period) == nil)
    precondition(timer.target(arrival:200.067,now:200.068,shown:200.080,period:period) == nil)
    print("Presentation clock",refresh,"Hz: 1800 arrivals, jitter, delayed callbacks and pauses passed")
}
if available {
    let png = FramePNG.encode(a)!
    let shot = CIImage(data:png)!
    precondition(shot.extent.width == 1280 && shot.extent.height == 720)
    print("Source PNG dimensions passed")
} else {print("SKIP: Core Image PNG readback unavailable")}
let routes44 = TestLeg.compareRoutes(scaler:3,hz:30)
func comparisonRow(_ i:Int, _ delay:Double,_ long:Int) -> TrialResult {
    var t = Trial()
    t.seconds = 10;t.inputs = 300;t.frames = 300
    t.delays = Array(repeating:delay,count:300)
    t.intervals = Array(repeating:33.33,count:300-long)+Array(repeating:50.1,count:long)
    return TrialResult(leg:routes44[i],trial:t)
}
let baseline44 = comparisonRow(0,55,0)
precondition(TrialResult.guidance([baseline44,comparisonRow(1,54.6,0)]).contains(AppLanguage.code == "pl" ? "Oba warianty" : "Both variants"))
precondition(TrialResult.guidance([baseline44,comparisonRow(1,40,0)]).contains("4.4"))
precondition(TrialResult.guidance([baseline44,comparisonRow(1,40,5)]).contains("4.3.1"))
precondition(TrialResult.guidance([baseline44]).contains(AppLanguage.code == "pl" ? "obu wariantów" : "both variants"))
print("A/B comparison: ties, P95, stutter and incomplete trials passed")

for gap in [49.999,50,50.001,66.67] {precondition(FrameGap.long(gap,hz:30))}
precondition(!FrameGap.long(33.34,hz:30) && FrameGap.long(33.33,hz:60))
let tradeoff = TrialResult.guidance([comparisonRow(0,64.28,1),comparisonRow(1,38.41,3)])
precondition(tradeoff.contains("25.87") && tradeoff.contains("4.4.1") && tradeoff.contains("4.3.1"))
var steady30 = Sample()
steady30.received = 30;steady30.presented = 30
steady30.intervals = Array(repeating:33.33,count:30)
var rough30 = steady30
rough30.intervals[2] = 50;rough30.intervals[4] = 50
var monitor441 = TimingGuard()
for i in 1...5 {precondition(monitor441.unstable(rough30,seconds:1,hz:30) == (i == 5))}
precondition(monitor441.reason == "jitter")
var auto441 = RouteRecovery()
func playback441(_ n:Int,visible:Bool = true) {
    for _ in 0..<n {auto441.monitor(steady30,seconds:1,hz:30,enabled:visible)}
}
auto441.fail("jitter")
playback441(5);playback441(60,visible:false)
precondition(auto441.remaining == 8)
playback441(7)
precondition(auto441.active && auto441.remaining == 1)
let restored = auto441.afterTest(cancelled:false,enabled:true,verified:true,trial:RouteRecovery())
precondition(!restored.active)
precondition(auto441.afterTest(cancelled:true,enabled:true,verified:true,trial:RouteRecovery()).remaining == 1)
precondition(auto441.afterTest(cancelled:false,enabled:false,verified:true,trial:RouteRecovery()).active)
playback441(1)
precondition(!auto441.active && auto441.attempts == 1)
for duration in [20,45] {
    auto441.fail("loss");playback441(duration-1)
    precondition(auto441.active && auto441.remaining == 1)
    playback441(1);precondition(!auto441.active)
}
var locked441 = auto441
locked441.fail("stall")
precondition(locked441.active && locked441.remaining == nil)
precondition(restored.afterTest(cancelled:false,enabled:true,verified:false,trial:locked441).active)
playback441(31)
precondition(auto441.attempts == 0)
print("Recovery, benchmark restoration, jitter thresholds and 25.87 ms comparison passed")

// The previous presentation may not have been reported when the next input arrives.
var tracked = PresentationClock(), goals = 0
for i in 0..<3600 {
    let now = 50.0+Double(i)/30.0
    let age = i%3 == 0 ? 1:2
    let source = 50.0+Double(i-age)/30.0
    let shown = source+0.030+(i == 137 ? 1.0/60:0)
    if let target = tracked.target(arrival:now,now:now+0.001,shown:shown,period:1.0/60,source:source) {
        precondition(abs(target-(now+0.030-0.25/60)) < 0.0001)
        goals += 1
    }
}
precondition(goals == 3598)
print("3600 inputs with alternating callback delay and isolated late feedback passed")

let input45 = nv12(75,128)
var order45 = MotionSequence()
var real45 = 0, middle45 = 0
for i in 0..<900 {
    let now = 1.0+Double(i)/30.0
    let arrival = now-0.007+(i%2 == 0 ? 0.001:-0.001)
    let pair = FramePair(image:input45,arrival:arrival,epoch:1)
    let first = order45.next(pair,now:now)!
    if i == 0 {
        precondition(first.1 == nil);real45 += 1
        precondition(order45.next(nil,now:now+1.0/60) == nil)
    } else {
        precondition(first.1 != nil && first.1!.arrival < arrival)
        middle45 += 1
        let actual = order45.next(nil,now:now+1.0/60)!
        precondition(actual.0.arrival == arrival && actual.1 == nil)
        real45 += 1
    }
}
precondition(real45 == 900 && middle45 == 899)
let restarted = FramePair(image:input45,arrival:31.0,epoch:2)
precondition(order45.next(restarted,now:31.01)!.1 == nil)
let late45 = FramePair(image:input45,arrival:31.1,epoch:2)
precondition(!late45.accepts(restarted))
precondition(!FramePair(image:a,arrival:31.132,epoch:2).accepts(late45))
precondition(order45.next(late45,now:31.1)!.1 == nil)
let pair45 = FramePair(image:input45,arrival:31.133,epoch:2)
precondition(order45.next(pair45,now:31.14)!.1 != nil)
precondition(order45.next(nil,now:31.24) == nil)
let split45 = Capture()
split45.shown(0,received:1,at:1.04)
split45.shown(0,received:1.033,at:1.05667,synthetic:true)
split45.finished(0,gpuMS:4,success:true,synthetic:true)
split45.shown(0,received:1.033,at:1.07333)
let meter45 = split45.report()
precondition(meter45.presented == 2 && meter45.generated == 1 && meter45.latency.count == 2)
precondition(meter45.generationGPU == [4] && meter45.gpu.isEmpty)
precondition(meter45.combinedIntervals.count == 2 && meter45.intervals.count == 1)
print("Frame generation sequence: 900 original, 899 intermediate slots, reconnect, late frame and counters passed")
if let gpu45 = MTLCreateSystemDefaultDevice() {
    precondition(Motion(gpu45)?.probe() == true)
    print("GPU motion probe passed")
} else {print("SKIP: Metal motion probe deferred to first use")}

// Cadence and benchmark regressions for 4.6.
for hz in [59,60,61] {
    for optimized in [true,false] {
        precondition(Route.select(hz:60,refresh:hz,sync:true,pace:true,optimized:optimized,visible:true) == .direct)
    }
}
for scaler in [3,4] {
    let order = TestLeg.motionPlan(scaler:scaler)
    precondition(order.map{$0.path} == [.legacy,.reference,.generated])
    precondition(order.allSatisfy{$0.scaler == scaler && $0.sync})
    var rows = [TrialResult]()
    for (i,leg) in order.enumerated() {
        var t = Trial()
        for _ in 0..<20 {
            var s = Sample()
            s.received = 30;s.presented = 30
            s.generated = [0,28,30][i]
            s.combinedIntervals = Array(repeating:i == 0 ? 33.33:16.67,count:30+s.generated)
            s.latency = Array(repeating:[49.0,63.0,52.0][i],count:30)
            s.generationGPU = Array(repeating:1.55,count:s.generated)
            t.add(s,seconds:1)
        }
        let summary = t.motionSummary(leg)
        precondition(summary.contains(number([30.0,58.0,60.0][i])+" FPS"))
        rows.append(TrialResult(leg:leg,trial:t))
    }
    let report46 = TrialResult.motionGuidance(rows)
    precondition(report46.contains("+2.00") && report46.contains("-11.00"))
    precondition(TrialResult.motionGuidance(Array(rows.prefix(2))).contains(AppLanguage.code == "pl" ? "Brak" : "Incomplete"))
    var wrong = rows[2].trial
    wrong.drops = 20
    rows[2] = TrialResult(leg:order[2],trial:wrong)
    precondition(TrialResult.motionGuidance(rows).contains(AppLanguage.code == "pl" ? "Brak" : "Incomplete"))
}
print("4.6 fixed 60 Hz path, A/B/C plans, independent counters, incomplete and lossy trials passed")
for fps in [29.97,30.00] {
    var clock = PairClock()
    var last = 0.0
    var seq = MotionSequence()
    var midCount = 0
    for i in 0..<3600 {
        let jitter = [0.0007,-0.0009,0.0012,-0.001,0.0][i % 5]
        let arrival = 30.0+Double(i)/fps+jitter
        let now = arrival+0.0003
        let middle = clock.midpoint(arrival:arrival,now:now)
        let actual = PairClock.original(midpoint:middle,arrival:arrival,now:middle+0.002)
        precondition(middle >= now && middle-arrival < 0.0036)
        precondition(actual-arrival <= 0.0221 && actual-middle > 0.015)
        if i > 0 {precondition((0.012...0.021).contains(middle-last))}
        let newer = FramePair(image:input45,arrival:arrival,epoch:1)
        let first = seq.next(newer,now:middle)!
        if i > 0 {
            precondition(first.1 != nil)
            midCount += 1
            let original = seq.next(nil,now:actual)!
            precondition(original.0.arrival == arrival && original.1 == nil)
        }
        last = actual
    }
    precondition(midCount == 3599)
    let wake = clock.midpoint(arrival:350,now:350.05)
    precondition(wake == 350.05 && PairClock.original(midpoint:wake,arrival:350,now:350.07) == 350.07)
    print("4.6 simulation",fps,"FPS, 3600 arrivals, USB jitter and late wake-up passed")
}

do {
    let entries = GuidePage.allCases.flatMap{$0.entries}
    let modes = GuidePage.picture.entries.filter{$0.index != nil}
    precondition(modes.compactMap{$0.index}.sorted() == Array(TestLeg.names.indices))
    for mode in modes {
        precondition(mode.title.hasPrefix(TestLeg.names[mode.index!]+" "))
        precondition(mode.body.count > 80 && mode.body.filter{$0 == "."}.count >= 2 && mode.button != nil)
    }
    let commands = entries.compactMap{$0.command}
    precondition(Set(commands) == Set(GuideCommand.allCases) && commands.count == Set(commands).count)
    precondition(entries.allSatisfy{!$0.title.isEmpty && !$0.body.isEmpty})
    precondition(GuidePage.help.entries.allSatisfy{$0.command == nil && $0.index == nil})
    precondition(GuidePage.diagnostics.entries.compactMap{$0.command}.filter{$0.startsTest}.count == 5)
    precondition(GuideLabel.input(width:1920,height:1080,fps:60,subtype:"420v",limited:true) == "1080p  ·  60 → 30 FPS  ·  NV12")
    precondition(GuideLabel.input(width:1280,height:720,fps:60,subtype:"420v",limited:false) == "720p  ·  60 FPS  ·  NV12")
    precondition(GuideLabel.input(width:640,height:480,fps:59.94,subtype:"2vuy",limited:false) == "640 × 480  ·  59.94 FPS  ·  UYVY")
    precondition(GuideLabel.input(width:1280,height:720,fps:30,subtype:"420f",limited:false) != GuideLabel.input(width:1280,height:720,fps:30,subtype:"420v",limited:false))
    print("4.7 guide passed:", modes.count, "modes,",commands.count,"unique commands, test grouping and signal labels")
}

do {
    for page in GuidePage.allCases {
        precondition(GuidePage.restored(String(describing:page)) == page)
        for entry in page.entries where entry.button == nil {
            if let command = entry.command {precondition(!command.closesPanel)}
        }
    }
    precondition(GuidePage.restored(nil) == .playback && GuidePage.restored("unknown") == .playback)
    precondition(GuideCommand.allCases.filter{$0.startsTest}.allSatisfy{$0.closesPanel})
    precondition(GuidePage.help.entries.contains{$0.title.contains("VSync")})
    let bounds = CGSize(width:1680,height:1050)
    precondition(HUDPlacement().origin(in:bounds) == CGPoint(x:16,y:76))
    let far = HUDPlacement(origin:CGPoint(x:3100,y:2000),in:bounds)
    precondition(far.fraction == CGPoint(x:1,y:1))
    precondition(far.origin(in:bounds) == CGPoint(x:1279,y:886))
    let dragged = HUDPlacement(origin:CGPoint(x:500,y:160),in:bounds)
    for sz in [bounds,CGSize(width:1104,height:690),CGSize(width:1090,height:420)] {
        let p = dragged.origin(in:sz)
        precondition(p.x >= 16 && p.y >= 76 && p.x+385 <= sz.width-16 && p.y+116 <= sz.height-48)
        let roundTrip = HUDPlacement(origin:p,in:sz)
        precondition(abs(roundTrip.fraction.x-dragged.fraction.x)<1e-8)
        precondition(abs(roundTrip.fraction.y-dragged.fraction.y)<1e-8)
    }
    precondition(HUDPlacement(x:.nan,y:.infinity).fraction == .zero)
    let failures = Capture()
    failures.shown(0,received:1,at:0)
    failures.finished(0,gpuMS:1,success:false)
    let counters = failures.report()
    precondition(counters.failures == 2 && counters.commandErrors == 1 && counters.missingPresentation == 1)
    precondition(failures.report().failures == 0)
    print("4.8 tab memory, switch policy, HUD drag bounds and split diagnostics passed")
}
do {
    let order = MotionBenchmark.rendererPlan
    precondition(order.map{$0.scaler} == [3,4,4,3] && order.allSatisfy{$0.path == .generated && $0.sync})
    var rows = [TrialResult]()
    for (i,leg) in order.enumerated() {
        var t = Trial()
        for _ in 0..<15 {
            var s = Sample()
            s.received = 30;s.presented = 30;s.generated = leg.scaler == 3 ? 30:29
            s.latency = Array(repeating:[47.0,56.0,58.0,51.0][i],count:30)
            s.combinedIntervals = Array(repeating:16.67,count:30+s.generated)
            if leg.scaler == 4 {s.combinedIntervals[0] = 33.33}
            t.add(s,seconds:1)
        }
        rows.append(TrialResult(leg:leg,trial:t))
    }
    let report = MotionBenchmark.report(rows)
    precondition(report.contains("Direct   60.00 FPS") && report.contains("Direct + FX   59.00 FPS"))
    precondition(report.contains("16.95") && report.contains("51.00 ms") && report.contains("58.00 ms"))
    precondition(MotionBenchmark.report(Array(rows.dropFirst())).contains(AppLanguage.code == "pl" ? "Niepełny" : "Incomplete"))
    rows.swapAt(0,1)
    precondition(MotionBenchmark.report(rows).contains(AppLanguage.code == "pl" ? "Niepełny" : "Incomplete"))
    rows.swapAt(0,1)
    var lossy = rows[1].trial;lossy.drops = 20
    rows[1] = TrialResult(leg:order[1],trial:lossy)
    precondition(MotionBenchmark.report(rows).contains(AppLanguage.code == "pl" ? "Niepełny" : "Incomplete"))
    print("4.8 renderer benchmark order, aggregated FPS, latency, hitch frequency and rejected trials passed")
}

do {
    precondition(LanguageChoice.system.resolved(["pl-PL","en-US"]) == "pl")
    precondition(LanguageChoice.system.resolved(["en_GB","pl-PL"]) == "en")
    precondition(LanguageChoice.system.resolved(["fr"]) == "en")
    precondition(LanguageChoice.polish.resolved(["en"]) == "pl")
    precondition(LanguageChoice.english.resolved(["pl"]) == "en")
    let polish = AppLanguage.code == "pl"
    precondition(GuidePage.picture.name == (polish ? "Obraz" : "Picture"))
    precondition(GuidePage.allCases.map{$0.name} == (polish ? ["Obraz","Płynność","Karta","Testy","Pomoc"] : ["Picture","Motion","Card","Tests","Help"]))
    precondition(TestLeg.names[1] == (polish ? "Szybkie" : "Fast"))
    precondition(Consent.video.service == "Camera" && Consent.audio.service == "Microphone")
    precondition(Consent.video.title == (polish ? "Kamera" : "Camera"))
    precondition(L("Missing translation") == "Missing translation")
    if polish {precondition(AppLanguage.translations.count >= 300)}
    print("CaptureView 5.0.1 language tests passed", AppLanguage.code)
}

do {
    var history = FrameHistory()
    history.append([16.67,33.33,.nan,-1],rate:60)
    precondition(history.times.count == 2 && history.isLong(33.33) && !history.isLong(16.67))
    history.append([33.33],rate:30)
    precondition(history.times.count == 1 && !history.isLong(33.33) && history.isLong(50))
    history.append(Array(repeating:33.33,count:125),rate:30)
    precondition(history.times.count == 120)
    precondition(GuidePage.find("  ").isEmpty && GuidePage.find("zzzzq").isEmpty)
    precondition(GuidePage.find("vSyNc").contains{$0.command == .vsync})
    precondition(GuidePage.find("direct fx").contains{$0.index == 4})
    let sharp = AppLanguage.code == "pl" ? "ostrosc" : "sharpening"
    precondition(GuidePage.find(sharp).contains{$0.command == .adaptive})
    let sample:[String:Any] = ["sync42":true,"video44.1920x1080.scaler":4,"video44.1920x1080.sharp":0.62,
        "captureView.language":"en","NSNavLastRootDirectory":"/some/path","sharp":1.5,"volume":Double.nan,
        "hudX48":-1.0,"video44.1280x720.scaler":9,"guidePage48":"picture","mode":"1080p 30 FPS",
        "video44.test.fast":true,"arbitrary":1,"AppleLanguages":["fr"]]
    let allowed = ProfileImport.settings(sample)
    precondition(Set(allowed.keys) == Set(["sync42","video44.1920x1080.scaler","video44.1920x1080.sharp","captureView.language","guidePage48","mode"]))
    precondition(ProfileImport.settings(["captureView.language":"fr","scaler42":12,"guidePage48":"missing"]).isEmpty)
    print("CaptureView 5.0.1 frame chart, localized search and preference import passed",AppLanguage.code)
}
