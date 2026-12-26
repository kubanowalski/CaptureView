import Foundation
import CoreVideo
import Metal

// Each pair contributes one midpoint followed by the unmodified newer frame.
// No history across a reconnect, timestamp jump, resize or mode switch.
struct FramePair {
    let image:CVPixelBuffer
    let arrival:Double
    let epoch:Int
    func accepts(_ older:FramePair) -> Bool {
        guard epoch == older.epoch,(0.019...0.048).contains(arrival-older.arrival),
              CVPixelBufferGetWidth(image) == CVPixelBufferGetWidth(older.image),
              CVPixelBufferGetHeight(image) == CVPixelBufferGetHeight(older.image),
              let a = Direct.coefficients(image), let b = Direct.coefficients(older.image) else {return false}
        return a == b && [image,older.image].allSatisfy {
            CVPixelBufferGetPixelFormatType($0) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        }
    }
}

struct MotionSequence {
    private(set) var previous:FramePair?
    private(set) var pending:FramePair?
    mutating func next(_ input:FramePair?,now:Double) -> (FramePair,FramePair?)? {
        if let source = pending {
            pending = nil
            if now-source.arrival <= 0.050 {previous = source;return (source,nil)}
            previous = nil
        }
        guard let input else {return nil}
        if let old = previous,input.accepts(old),now-input.arrival < 0.025 {
            pending = input
            return (input,old)
        }
        previous = input
        return (input,nil)
    }
}

final class Motion {
    // Estimate displacement symmetrically around each 16x16 tile. Search starts
    // at rest, prefers small moves on ties, then refines to single-pixel steps.
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    constexpr sampler lin(coord::normalized, address::clamp_to_edge, filter::linear);
    inline float scorePair(texture2d<float> a, texture2d<float> b, float2 center,
                           float2 motion, float2 px) {
        float total = 0.0f;
        for (int j=-1;j<=1;++j) {
            for (int i=-1;i<=1;++i) {
                float2 p = center + float2(float(i),float(j))*5.0f;
                float y0 = a.sample(lin,(p-motion*0.5f)*px,level(0.0f)).r;
                float y1 = b.sample(lin,(p+motion*0.5f)*px,level(0.0f)).r;
                total += abs(y0-y1);
            }
        }
        return total/9.0f + 0.00055f*(abs(motion.x)+abs(motion.y));
    }
    kernel void blocks(texture2d<float> a [[texture(0)]], texture2d<float> b [[texture(1)]],
                       texture2d<float, access::write> field [[texture(2)]],
                       uint2 gid [[thread_position_in_grid]]) {
        if (gid.x >= field.get_width() || gid.y >= field.get_height()) return;
        float2 px = 1.0f / float2(a.get_width(),a.get_height());
        float2 p = float2(gid)*16.0f+8.0f;
        float2 v = float2(0.0f);
        float still = scorePair(a,b,p,v,px), best = still;
        if (still > 0.008f) {
            for (int stridePx=8;stridePx>0;stridePx/=2) {
                float2 origin = v;
                for (int j=-1;j<=1;++j) for (int i=-1;i<=1;++i) {
                    if (i==0 && j==0) continue;
                    float2 d = origin + float2(float(i),float(j))*float(stridePx);
                    float cost = scorePair(a,b,p,d,px);
                    if (cost < best) {best=cost;v=d;}
                }
            }
        }
        float confidence = smoothstep(0.004f,0.030f,still-best)*(1.0f-smoothstep(0.045f,0.115f,best));
        field.write(float4(v,confidence,best),gid);
    }
    kernel void midpoint(texture2d<float> y0 [[texture(0)]],texture2d<float> uv0 [[texture(1)]],
                         texture2d<float> y1 [[texture(2)]],texture2d<float> uv1 [[texture(3)]],
                         texture2d<float> field [[texture(4)]],
                         texture2d<float,access::write> yOut [[texture(5)]],
                         texture2d<float,access::write> uvOut [[texture(6)]],
                         constant uint &refined [[buffer(0)]],
                         uint2 gid [[thread_position_in_grid]]) {
        if (gid.x>=yOut.get_width() || gid.y>=yOut.get_height()) return;
        float2 px = 1.0f/float2(yOut.get_width(),yOut.get_height());
        float2 xy = float2(gid)+0.5f;
        float2 p = xy*px;
        float4 flow = field.sample(lin,xy/(16.0f*float2(field.get_width(),field.get_height())),level(0.0f));
        float2 d = 0.5f*flow.xy*px;
        float a = y0.sample(lin,p-d,level(0.0f)).r, b = y1.sample(lin,p+d,level(0.0f)).r;
        float old = y0.read(gid).r;
        float trust = flow.z*(1.0f-smoothstep(0.055f,0.180f,abs(a-b)));
        if (refined != 0u) {
            // Static elements (including HUD text) should keep their original
            // pixels even if their tile moves with a panning background.
            float change = abs(old-y1.read(gid).r);
            float4 tile = field.read(gid/16u);
            float boundary = smoothstep(2.0f,7.0f,length(tile.xy-flow.xy));
            float valid = 1.0f-smoothstep(0.030f,0.110f,abs(a-b)-change);
            trust *= smoothstep(0.006f,0.035f,change)*valid*(1.0f-0.8f*boundary);
            if (any(p-d < float2(0)) || any(p+d < float2(0)) ||
                any(p-d > float2(1)) || any(p+d > float2(1))) trust = 0.0f;
        }
        float y = mix(old,0.5f*(a+b),trust);
        yOut.write(float4(y,0.0f,0.0f,1.0f),gid);
        if (((gid.x|gid.y)&1u)==0u) {
            float2 q = p+0.5f*px;
            float2 ca = uv0.sample(lin,q-d,level(0.0f)).rg;
            float2 cb = uv1.sample(lin,q+d,level(0.0f)).rg;
            float uvTrust = trust;
            if (refined != 0u) uvTrust *= 1.0f-smoothstep(0.07f,0.21f,length(ca-cb));
            float2 c = mix(uv0.read(gid/2u).rg,0.5f*(ca+cb),uvTrust);
            uvOut.write(float4(c,0.0f,1.0f),gid/2u);
        }
    }
    """
    let device:MTLDevice
    let blocks,midpoint:MTLComputePipelineState
    var field,luma,chroma:MTLTexture?
    init?(_ gpu:MTLDevice) {
        device = gpu
        do {
            let library = try gpu.makeLibrary(source:Self.source,options:nil)
            guard let first = library.makeFunction(name:"blocks"),let second = library.makeFunction(name:"midpoint") else {return nil}
            blocks = try gpu.makeComputePipelineState(function:first)
            midpoint = try gpu.makeComputePipelineState(function:second)
        } catch {NSLog("CaptureView motion: %@",String(describing:error));return nil}
    }
    func texture(_ w:Int,_ h:Int,_ format:MTLPixelFormat,shared:Bool = false) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
        d.storageMode = shared ? .shared:.private
        d.usage = [.shaderRead,.shaderWrite]
        return device.makeTexture(descriptor:d)
    }
    func synthesize(_ a:MTLTexture,_ u:MTLTexture,_ b:MTLTexture,_ v:MTLTexture,
                    _ cmd:MTLCommandBuffer,probe:Bool = false,refined:Bool = true) -> (MTLTexture,MTLTexture)? {
        let w = a.width,h = a.height
        guard b.width == w,b.height == h,w%2 == 0,h%2 == 0 else {return nil}
        if luma?.width != w || luma?.height != h || field == nil || chroma == nil || probe {
            field = texture((w+15)/16,(h+15)/16,.rgba16Float)
            luma = texture(w,h,.r8Unorm,shared:probe)
            chroma = texture(w/2,h/2,.rg8Unorm,shared:probe)
        }
        guard let field,let luma,let chroma else {return nil}
        func run(_ pipeline:MTLComputePipelineState,_ sources:[MTLTexture],_ size:MTLTexture) -> Bool {
            guard let enc = cmd.makeComputeCommandEncoder() else {return false}
            enc.setComputePipelineState(pipeline)
            if sources.count == 7 {
                var flag:UInt32 = refined ? 1:0
                enc.setBytes(&flag,length:MemoryLayout<UInt32>.size,index:0)
            }
            for (i,t) in sources.enumerated() {enc.setTexture(t,index:i)}
            enc.dispatchThreadgroups(MTLSize(width:(size.width+7)/8,height:(size.height+7)/8,depth:1),
                                     threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
            enc.endEncoding();return true
        }
        guard run(blocks,[a,b,field],field),run(midpoint,[a,u,b,v,field,luma,chroma],luma) else {return nil}
        return (luma,chroma)
    }
    func encode(_ a:CVPixelBuffer,_ b:CVPixelBuffer,_ direct:Direct,_ sharp:Float,_ adaptive:Bool,
                _ cmd:MTLCommandBuffer,_ dst:MTLTexture,refined:Bool) -> Bool {
        guard let (kr,kb) = Direct.coefficients(b),let (y0,c0) = direct.planes(a,cmd),
              let (y1,c1) = direct.planes(b,cmd),let (y,c) = synthesize(y0,c0,y1,c1,cmd,refined:refined) else {return false}
        return direct.display(y,c,kr,kb,sharp,cmd,dst,adaptive)
    }
    // A translated ramp has an exact midpoint. Verify chroma and luma without
    // reading back a single live USB pixel.
    func probe() -> Bool {
        let w = 64,h = 48
        guard let a = texture(w,h,.r8Unorm,shared:true),let b = texture(w,h,.r8Unorm,shared:true),
              let u = texture(w/2,h/2,.rg8Unorm,shared:true),let queue = device.makeCommandQueue(),
              let cmd = queue.makeCommandBuffer() else {return false}
        let region = MTLRegionMake2D(0,0,w,h)
        var bytes = (0..<(w*h)).map{UInt8(32+($0%w)*3)}
        bytes.withUnsafeBytes {a.replace(region:region,mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w)}
        bytes = bytes.map{$0-24}
        bytes.withUnsafeBytes {b.replace(region:region,mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w)}
        let neutral = [UInt8](repeating:128,count:w*h/2)
        neutral.withUnsafeBytes {u.replace(region:MTLRegionMake2D(0,0,w/2,h/2),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w)}
        guard let (y,c) = synthesize(a,u,b,u,cmd,probe:true) else {return false}
        cmd.commit();cmd.waitUntilCompleted()
        guard cmd.status == .completed else {return false}
        var sample:UInt8 = 0,uv = [UInt8](repeating:0,count:2)
        y.getBytes(&sample,bytesPerRow:1,from:MTLRegionMake2D(32,24,1,1),mipmapLevel:0)
        c.getBytes(&uv,bytesPerRow:2,from:MTLRegionMake2D(16,12,1,1),mipmapLevel:0)
        return abs(Int(sample)-116) <= 1 && uv == [128,128]
    }
}
