import CoreImage
import MetalFX

struct FXSize: Equatable {
    let width:Int, height:Int, outW:Int, outH:Int
    init?(_ source:CGRect,_ bounds:CGRect) {
        let (scale,fit,_) = Picture.layout(source,bounds)
        guard scale > 1, scale.isFinite, source.width > 0, source.height > 0 else {return nil}
        width = Int(source.width);height = Int(source.height)
        outW = min(Int(bounds.width),Int(fit.width.rounded()))
        outH = min(Int(bounds.height),Int(fit.height.rounded()))
        if outW <= width || outH <= height {return nil}
    }
}

// Order in raw Metal memory: top left, top right, bottom left, bottom right.
// The source pattern uses Core Image coordinates (positive y points up).
enum FXOrientation:String,CaseIterable {
    case upright, flipY, flipX, flipXY
    var pattern:[Int] {
        switch self {
        case .upright: return [0,1,2,3]
        case .flipY: return [2,3,0,1]
        case .flipX: return [1,0,3,2]
        case .flipXY: return [3,2,1,0]
        }
    }
    static func detect(_ measured:[Int]) -> Self? {
        allCases.first { $0.pattern == measured }
    }
    func transform(_ e:CGRect) -> CGAffineTransform {
        let x = self == .flipX || self == .flipXY
        let y = self == .flipY || self == .flipXY
        return CGAffineTransform(a:x ? -1:1,b:0,c:0,d:y ? -1:1,tx:x ? e.minX+e.maxX:0,ty:y ? e.minY+e.maxY:0)
    }
    static func classify(_ bgra:[UInt8]) -> Int {
        guard bgra.count == 4, bgra[3] > 192 else {return -1}
        switch (bgra[2]>180,bgra[1]>180,bgra[0]>180) {
        case (true,true,true):return 0
        case (true,false,false):return 1
        case (false,true,false):return 2
        case (false,false,true):return 3
        default:return -1
        }
    }
}

// Input/output textures are reused on one ordered, hazard-tracked Metal queue.
final class SpatialPass {
    private(set) var orientation:FXOrientation = .upright
    let size: FXSize
    let scaler:MTLFXSpatialScaler
    let source:MTLTexture, scaled:MTLTexture
    init?(device:MTLDevice,size:FXSize) {
        self.size = size
        let config = MTLFXSpatialScalerDescriptor()
        config.inputWidth = size.width;config.inputHeight = size.height
        config.outputWidth = size.outW;config.outputHeight = size.outH
        config.colorTextureFormat = .bgra8Unorm;config.outputTextureFormat = .bgra8Unorm
        config.colorProcessingMode = .perceptual
        guard let fx = config.makeSpatialScaler(device:device) else {return nil}
        func texture(_ w:Int,_ h:Int,_ required:MTLTextureUsage) -> MTLTexture? {
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
            desc.storageMode = .private
            desc.usage = required.union([.shaderRead,.shaderWrite,.renderTarget])
            return device.makeTexture(descriptor:desc)
        }
        guard let src = texture(size.width,size.height,fx.colorTextureUsage),
              let dst = texture(size.outW,size.outH,fx.outputTextureUsage) else {return nil}
        scaler = fx;source = src;scaled = dst
        fx.colorTexture = src;fx.outputTexture = dst
        fx.inputContentWidth = size.width;fx.inputContentHeight = size.height
    }

    // A one-time probe on a background queue for each new scaler size.
    // The test uses a synthetic pattern only; never read back captured frames.
    func probe(_ device:MTLDevice) -> Bool {
        guard let queue = device.makeCommandQueue(),let space = CGColorSpace(name:CGColorSpace.sRGB) else {return false}
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:size.outW,height:size.outH,mipmapped:false)
        desc.storageMode = .shared
        desc.usage = [.renderTarget,.shaderRead,.shaderWrite]
        guard let dst = device.makeTexture(descriptor:desc) else {return false}
        let w = CGFloat(size.width)/2, h = CGFloat(size.height)/2
        let colors:[CIColor] = [.white,.red,.green,.blue]
        var pattern = CIImage.empty()
        for i in 0..<4 {
            let rect = CGRect(x:i%2 == 0 ? 0:w,y:i<2 ? h:0,width:w,height:h)
            pattern = CIImage(color:colors[i]).cropped(to:rect).composited(over:pattern)
        }
        let ci = CIContext(mtlCommandQueue:queue,options:[.cacheIntermediates:false])
        func measure() -> FXOrientation? {
            guard let cmd = queue.makeCommandBuffer(),
                  encode(image:pattern,sharp:0.35,context:ci,buffer:cmd,target:dst,space:space) else {return nil}
            cmd.commit();cmd.waitUntilCompleted()
            guard cmd.status == .completed else {return nil}
            var markers = [Int]()
            for i in 0..<4 {
                var bytes = [UInt8](repeating:0,count:4)
                let x = (1 + 2*(i%2))*size.outW/4, y = (1 + 2*(i/2))*size.outH/4
                dst.getBytes(&bytes,bytesPerRow:4,from:MTLRegionMake2D(x,y,1,1),mipmapLevel:0)
                markers.append(FXOrientation.classify(bytes))
            }
            return FXOrientation.detect(markers)
        }
        orientation = .upright
        guard let result = measure() else {return false}
        orientation = result
        // Every supported reflection is its own inverse. Never enable an unverified correction.
        return result == .upright || measure() == .upright
    }
    func encode(image:CIImage,sharp:Double,context:CIContext,buffer:MTLCommandBuffer,target:MTLTexture,space:CGColorSpace) -> Bool {
        let input = sharp > 0 ? image.clampedToExtent().applyingFilter("CISharpenLuminance",parameters:[kCIInputSharpnessKey:sharp,kCIInputRadiusKey:1.0]).cropped(to:image.extent) : image
        let corrected = input.transformed(by:orientation.transform(image.extent))
        context.render(corrected,to:source,commandBuffer:buffer,bounds:image.extent,colorSpace:space)
        return upscale(buffer:buffer,target:target)
    }

    // Direct wrote a top-left-origin RGB image into the native-size input.
    // The flip measured for Core Image does not apply to a Metal render pass.
    func upscale(buffer:MTLCommandBuffer,target:MTLTexture) -> Bool {
        guard target.width >= size.outW && target.height >= size.outH else {return false}
        scaler.encode(commandBuffer:buffer)
        if target.width != size.outW || target.height != size.outH {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,1)
            pass.colorAttachments[0].storeAction = .store
            guard let clear = buffer.makeRenderCommandEncoder(descriptor:pass) else {return false}
            clear.endEncoding()
        }
        guard let blit = buffer.makeBlitCommandEncoder() else {return false}
        let origin = MTLOrigin(x:(target.width-size.outW)/2,y:(target.height-size.outH)/2,z:0)
        blit.copy(from:scaled,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),
                  sourceSize:MTLSize(width:size.outW,height:size.outH,depth:1),
                  to:target,destinationSlice:0,destinationLevel:0,destinationOrigin:origin)
        blit.endEncoding()
        return true
    }
}

final class Spatial {
    let device:MTLDevice
    let available:Bool
    private var current:SpatialPass?
    var correction:String {
        if failed { return "fallback" }
        return current?.orientation.rawValue ?? (requested == nil ? "idle":"probing")
    }
    private var requested:FXSize?
    private let build = DispatchQueue(label:"CaptureView.FX",qos:.userInitiated)
    private var pending:DispatchWorkItem?
    private(set) var failed = false
    init(device:MTLDevice) {
        self.device = device
        available = MTLFXSpatialScalerDescriptor.supportsDevice(device)
    }
    func reset() {pending?.cancel();requested = nil;current = nil;failed = false}
    func disable() {reset();failed = true}
    private var nativeInput = false
    func pass(_ size:FXSize, direct:Direct? = nil) -> SpatialPass? {
        let native = direct != nil
        if native != nativeInput {reset();nativeInput = native}
        guard available && !failed else {return nil}
        if requested != size {
            reset(); requested = size
            let device = self.device
            let work = DispatchWorkItem { [weak self] in
                let candidate = SpatialPass(device:device,size:size)
                let result:SpatialPass?
                if let direct,let candidate {
                    result = direct.probe(fx:candidate) ? candidate:nil
                } else {result = candidate?.probe(device) == true ? candidate : nil}
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.requested == size, self.nativeInput == native else {return}
                    self.current = result
                    self.failed = result == nil
                }
            }
            pending = work
            build.asyncAfter(deadline:.now()+0.18,execute:work)
        }
        return current
    }
}
