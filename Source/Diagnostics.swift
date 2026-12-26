import Foundation
import CoreVideo

// Measurements cover decoded NV12 or BGRA pixels, not unique frames rendered by the console.
enum Difference { case first, identical, similar, changed }

final class FrameComparison {
    private var previous: CVPixelBuffer?
    func reset() { previous = nil }
    func compare(_ frame: CVPixelBuffer) -> Difference {
        defer { previous = frame }
        let w = CVPixelBufferGetWidth(frame), h = CVPixelBufferGetHeight(frame)
        guard let old = previous, CVPixelBufferGetWidth(old) == w, CVPixelBufferGetHeight(old) == h,
              CVPixelBufferGetPixelFormatType(frame) == CVPixelBufferGetPixelFormatType(old),
              CVPixelBufferLockBaseAddress(old,.readOnly) == kCVReturnSuccess else {return .first}
        defer {CVPixelBufferUnlockBaseAddress(old,.readOnly)}
        guard CVPixelBufferLockBaseAddress(frame,.readOnly) == kCVReturnSuccess else {return .first}
        defer {CVPixelBufferUnlockBaseAddress(frame,.readOnly)}
        if CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange {
            var same = true
            for plane in 0..<2 {
                guard let p = CVPixelBufferGetBaseAddressOfPlane(old,plane), let q = CVPixelBufferGetBaseAddressOfPlane(frame,plane) else {return .first}
                let sa = CVPixelBufferGetBytesPerRowOfPlane(old,plane), sb = CVPixelBufferGetBytesPerRowOfPlane(frame,plane)
                for y in 0..<CVPixelBufferGetHeightOfPlane(frame,plane) {
                    if memcmp(p.advanced(by:y*sa),q.advanced(by:y*sb),w) != 0 {same = false;break}
                }
                if !same { break }
            }
            if same {return .identical}
            var count = 0, distance = 0, strong = 0
            for plane in 0..<2 {
                guard let p = CVPixelBufferGetBaseAddressOfPlane(old,plane),let q = CVPixelBufferGetBaseAddressOfPlane(frame,plane) else {return .first}
                let sa = CVPixelBufferGetBytesPerRowOfPlane(old,plane),sb = CVPixelBufferGetBytesPerRowOfPlane(frame,plane)
                let dx = max(2,w/128/2*2),dy = max(1,h/72)
                for y in stride(from:dy/2,to:CVPixelBufferGetHeightOfPlane(frame,plane),by:dy) {
                    let a = p.advanced(by:y*sa).assumingMemoryBound(to:UInt8.self)
                    let b = q.advanced(by:y*sb).assumingMemoryBound(to:UInt8.self)
                    for x in stride(from:0,to:w-1,by:dx) {
                        let v = plane == 0 ? abs(Int(a[x])-Int(b[x])) :
                            max(abs(Int(a[x])-Int(b[x])),abs(Int(a[x+1])-Int(b[x+1])))
                        distance += v;count += 1
                        if v > 8 {strong += 1}
                    }
                }
            }
            return distance*4 < count*5 && strong*100 < count ? .similar : .changed
        }
        guard CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA else {return .first}
        guard let a = CVPixelBufferGetBaseAddress(old), let b = CVPixelBufferGetBaseAddress(frame) else {return .first}
        let sa = CVPixelBufferGetBytesPerRow(old), sb = CVPixelBufferGetBytesPerRow(frame)
        var same = true
        for y in 0..<h {
            if memcmp(a.advanced(by:y*sa),b.advanced(by:y*sb),w*4) != 0 {same = false; break}
        }
        if same {return .identical}
        // Near matches tolerate minor variation from recompressing a still scene.
        let dx = max(1,w/128), dy = max(1,h/72)
        var samples = 0, distance = 0, strong = 0
        for y in stride(from:dy/2,to:h,by:dy) {
            let p = a.advanced(by:y*sa).assumingMemoryBound(to:UInt8.self)
            let q = b.advanced(by:y*sb).assumingMemoryBound(to:UInt8.self)
            for x in stride(from:dx/2,to:w,by:dx) {
                let i = x*4
                let v = abs(Int(p[i])-Int(q[i])) + 2*abs(Int(p[i+1])-Int(q[i+1])) + abs(Int(p[i+2])-Int(q[i+2]))
                distance += v; samples += 1
                if v > 32 {strong += 1}
            }
        }
        return distance < samples*5 && strong*100 < samples ? .similar : .changed
    }
}

func percentile(_ values:[Double],_ fraction:Double) -> Double? {
    guard !values.isEmpty else {return nil}
    return values.sorted()[max(0,min(values.count-1,Int(ceil(fraction*Double(values.count)))-1))]
}
func number(_ value:Double?) -> String {
    guard let value,value.isFinite else {return ""}
    return String(format:"%.2f",locale:Locale(identifier:"en_US_POSIX"),value)
}
struct Sample {
    var generated = 0,combinedIntervals = [Double](),generationGPU = [Double]()
    var delivery = [Double](), drawable = [Double](), encoding = [Double](), submitted = [Double]()
    var pixel = ""
    var busy = 0
    var missingPresentation = 0, commandErrors = 0
    var failures:Int {missingPresentation + commandErrors}
    var latency = [Double](), gpu = [Double](), intervals = [Double]()
    var received = 0, presented = 0, drops = 0, skipped = 0
    var exact = 0, similar = 0, changed = 0
    var gaps = 0, total = 0.0, peak = 0.0
    var width = 0, height = 0
    mutating func record(_ difference:Difference, gap:Double) {
        received += 1
        switch difference {
        case .identical: exact += 1
        case .similar: similar += 1
        case .changed: changed += 1
        case .first: break
        }
        if gap.isFinite && gap > 0 { gaps += 1; total += gap; peak = max(peak,gap) }
    }
    var meanMS:Double { 1000*total/Double(max(1,gaps)) }
}

final class Metrics {
    static let header = "time,mode,active,output,fullscreen,sharp,seconds,inputFPS,presentedFPS,avDrops,overwritten,meanPTS_ms,maxPTS_ms,screenHzMax,visible,scaler,audio,identical,similar,changed,configurationAttempts,canvasWidth,canvasHeight,pixel,requestedScaler,lowLatency,analysis,appP50ms,appP95ms,gpuP50ms,gpuP95ms,gpuBusyDrops,renderFailures,displayP95ms,benchmark,stable,metalFXCorrection,vsync,drawWaitP50ms,callbackToDrawP50ms,encodeP50ms,commitToDisplayP50ms,testLeg,directStatus,paced30,displayAwake,measuredHz,route,autoFallback,adaptive,displayP99ms,longIntervals,fallbackReason,retryCount,stableSecondsNeeded,phaseShifts,generatedFrames,totalFPS,combinedP95ms,generationGpuP50ms,combinedP99ms,combinedLongIntervals,missingPresentation,gpuCommandErrors,testStep,optionsVisible"
    let path:URL
    private let io = DispatchQueue(label:"CaptureView.metrics",qos:.utility)
    private var file: FileHandle?
    let ready: Bool
    init(path:URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/CaptureView")) {
        self.path = path
        do {
            try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
            let url = path.appendingPathComponent("fps-\(Int(Date().timeIntervalSince1970))-v501.csv")
            try Data((Self.header+"\n").utf8).write(to:url,options:.withoutOverwriting)
            file = try FileHandle(forWritingTo:url)
            try file?.seekToEnd()
            ready = true
        } catch {file = nil; ready = false}
    }
    func write(_ fields:[String]) {
        let row = fields.map { $0.replacingOccurrences(of:",",with:".") }.joined(separator:",")
        io.async {try? self.file?.write(contentsOf:Data((row+"\n").utf8))}
    }
    func summary(_ result:String,id:String) {
        let url = path.appendingPathComponent("test-\(id)-v501.txt")
        io.async {try? Data(result.utf8).write(to:url,options:.atomic)}
    }
    func flush() {io.sync {try? file?.synchronize()} }
}
