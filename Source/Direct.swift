import Foundation
import CoreVideo
import Metal

// One render pass. Plane 0 is Y, plane 1 is interleaved CbCr, both video range.
final class Direct {
    private static let code = """
    #include <metal_stdlib>
    using namespace metal;
    struct VertexOut { float4 position [[position]]; float2 uv; };
    vertex VertexOut fullscreen(uint i [[vertex_id]]) {
        float2 p = float2(i == 1 ? 2.0f : 0.0f, i == 2 ? 2.0f : 0.0f);
        VertexOut out;
        out.position = float4(p.x*2.0f-1.0f, 1.0f-p.y*2.0f, 0.0f, 1.0f);
        out.uv = p;
        return out;
    }
    fragment half4 displayNV12(VertexOut in [[stage_in]], texture2d<float> luma [[texture(0)]],
                              texture2d<float> chroma [[texture(1)]], constant float4 &settings [[buffer(0)]]) {
        constexpr sampler linearSampler(coord::normalized, address::clamp_to_edge, filter::linear);
        float y = luma.sample(linearSampler,in.uv).r;
        float2 c = (chroma.sample(linearSampler,in.uv).rg - float2(128.0f/255.0f))*(255.0f/224.0f);
        if (settings.x > 0.0f) {
            float2 d = 1.0f/float2(luma.get_width(), luma.get_height());
            float4 crossY = float4(luma.sample(linearSampler,in.uv + float2(d.x,0)).r,
                                   luma.sample(linearSampler,in.uv - float2(d.x,0)).r,
                                   luma.sample(linearSampler,in.uv + float2(0,d.y)).r,
                                   luma.sample(linearSampler,in.uv - float2(0,d.y)).r);
            float detail = y-dot(crossY,float4(0.25f));
            if (settings.w > 0.5f) {
                float lo = min(y,min(min(crossY.x,crossY.y),min(crossY.z,crossY.w)));
                float hi = max(y,max(max(crossY.x,crossY.y),max(crossY.z,crossY.w)));
                float contrast = hi-lo;
                float gain = smoothstep(0.012f,0.055f,contrast) * (1.0f-0.8f*smoothstep(0.18f,0.55f,contrast));
                float amount = clamp(detail*settings.x*1.65f*gain,-0.032f,0.032f);
                y = clamp(y+amount,lo-0.008f,hi+0.008f);
            } else {
                y += clamp(detail * settings.x, -0.035f, 0.035f);
            }
        }
        y = (y-16.0f/255.0f)*(255.0f/219.0f);
        float kr = settings.y, kb = settings.z;
        float r = y + 2.0f*(1.0f-kr)*c.y;
        float b = y + 2.0f*(1.0f-kb)*c.x;
        float g = (y-kr*r-kb*b)/(1.0f-kr-kb);
        return half4(half3(saturate(float3(r,g,b))),1.0h);
    }
    """
    let device:MTLDevice
    private let pipeline:MTLRenderPipelineState
    private let cache:CVMetalTextureCache

    init?(_ gpu:MTLDevice) {
        device = gpu
        var tmp:CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(nil,nil,gpu,nil,&tmp) == kCVReturnSuccess, let tmp else {return nil}
        cache = tmp
        do {
            let library = try gpu.makeLibrary(source:Self.code, options:nil)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name:"fullscreen")
            descriptor.fragmentFunction = library.makeFunction(name:"displayNV12")
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try gpu.makeRenderPipelineState(descriptor:descriptor)
        } catch {NSLog("Metal Direct: %@",String(describing:error)); return nil}
    }
    static func coefficients(_ frame:CVPixelBuffer) -> (Float,Float)? {
        let matrix = CVBufferCopyAttachment(frame,kCVImageBufferYCbCrMatrixKey,nil)
        if let m = matrix {
            if CFEqual(m,kCVImageBufferYCbCrMatrix_ITU_R_601_4) {return (0.299,0.114)}
            if !CFEqual(m,kCVImageBufferYCbCrMatrix_ITU_R_709_2) {return nil}
        }
        return (0.2126,0.0722)
    }
    func encode(_ frame:CVPixelBuffer,_ sharp:Float,_ buffer:MTLCommandBuffer,_ dst:MTLTexture,adaptive:Bool = false) -> Bool {
        guard CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
              CVPixelBufferGetPlaneCount(frame) == 2,let (kr,kb) = Self.coefficients(frame) else {return false}
        guard let (yt,uvt) = planes(frame,buffer) else {return false}
        return display(yt,uvt,kr,kb,sharp,buffer,dst,adaptive)
    }
    func planes(_ frame:CVPixelBuffer,_ buffer:MTLCommandBuffer) -> (MTLTexture,MTLTexture)? {
        func plane(_ index:Int,_ format:MTLPixelFormat) -> CVMetalTexture? {
            var wrapper: CVMetalTexture?
            guard CVMetalTextureCacheCreateTextureFromImage(nil,cache,frame,nil,format,
                        CVPixelBufferGetWidthOfPlane(frame,index),CVPixelBufferGetHeightOfPlane(frame,index),index,&wrapper) == kCVReturnSuccess else {return nil}
            return wrapper
        }
        guard let y = plane(0,.r8Unorm),let uv = plane(1,.rg8Unorm),
              let yt = CVMetalTextureGetTexture(y),let uvt = CVMetalTextureGetTexture(uv) else {return nil}
        buffer.addCompletedHandler { _ in withExtendedLifetime((frame,y,uv)) {} }
        return (yt,uvt)
    }
    func display(_ yt:MTLTexture,_ uvt:MTLTexture,_ kr:Float,_ kb:Float,_ sharp:Float,_ buffer:MTLCommandBuffer,_ dst:MTLTexture,_ adaptive:Bool) -> Bool {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = dst
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,1)
        pass.colorAttachments[0].storeAction = .store
        guard let enc = buffer.makeRenderCommandEncoder(descriptor:pass) else {return false}
        let (_,rect,offset) = Picture.layout(CGRect(x:0,y:0,width:yt.width,height:yt.height),CGRect(x:0,y:0,width:dst.width,height:dst.height))
        let fit = rect.applying(offset)
        enc.setViewport(MTLViewport(originX:fit.minX,originY:fit.minY,width:min(fit.width,Double(dst.width)-fit.minX),height:min(fit.height,Double(dst.height)-fit.minY),znear:0,zfar:1))
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentTexture(yt,index:0);enc.setFragmentTexture(uvt,index:1)
        var v = SIMD4<Float>(sharp,kr,kb,adaptive && yt.width == 1280 && yt.height == 720 ? 1:0)
        enc.setFragmentBytes(&v,length:MemoryLayout.size(ofValue:v),index:0)
        enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        enc.endEncoding()
        return true
    }

    // Only the synthetic test pattern is ever read back from the GPU.
    func probe(fx:SpatialPass? = nil) -> Bool {
        let w = fx?.size.width ?? 64, h = fx?.size.height ?? 64
        let dw = fx?.size.outW ?? 144, dh = fx?.size.outH ?? 128
        var pixel:CVPixelBuffer?
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String:[:] as [String:Any],
                     kCVPixelBufferMetalCompatibilityKey as String:true] as CFDictionary
        guard CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,attrs,&pixel) == kCVReturnSuccess,
              let pixel,CVPixelBufferLockBaseAddress(pixel,[]) == kCVReturnSuccess else {return false}
        let lumas:[UInt8] = [235,63,173,32]
        let cb:[UInt8] = [128,102,42,240],cr:[UInt8] = [128,240,26,118]
        for plane in 0...1 {
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pixel,plane) else {CVPixelBufferUnlockBaseAddress(pixel,[]);return false}
            let h = CVPixelBufferGetHeightOfPlane(pixel,plane)
            for row in 0..<h {
                let p = base.advanced(by:row*CVPixelBufferGetBytesPerRowOfPlane(pixel,plane)).assumingMemoryBound(to:UInt8.self)
                for x in 0..<w {
                    let index = (row >= h/2 ? 2:0)+(x >= w/2 ? 1:0)
                    p[x] = plane == 0 ? lumas[index] : (x%2 == 0 ? cb[index]:cr[index])
                }
            }
        }
        CVPixelBufferUnlockBaseAddress(pixel,[])
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:dw,height:dh,mipmapped:false)
        desc.storageMode = .shared;desc.usage = .renderTarget
        guard let queue = device.makeCommandQueue(),let cmd = queue.makeCommandBuffer(),
              let dst = device.makeTexture(descriptor:desc),encode(pixel,0.35,cmd,fx?.source ?? dst) else {return false}
        if let fx,!fx.upscale(buffer:cmd,target:dst) {return false}
        cmd.commit();cmd.waitUntilCompleted()
        guard cmd.status == .completed else {return false}
        for i in 0...3 {
            var bytes = [UInt8](repeating:0,count:4)
            dst.getBytes(&bytes,bytesPerRow:4,from:MTLRegionMake2D(dw*(1+2*(i%2))/4,dh*(1+2*(i/2))/4,1,1),mipmapLevel:0)
            if FXOrientation.classify(bytes) != i {return false}
        }
        return true
    }
}
