import CoreImage
import CoreGraphics

enum Picture {
    static func layout(_ source:CGRect,_ bounds:CGRect) -> (CGFloat,CGRect,CGAffineTransform) {
        let factor = min(bounds.width/source.width,bounds.height/source.height)
        let target = CGRect(x:0,y:0,width:source.width*factor,height:source.height*factor)
        let offset = CGAffineTransform(translationX:(bounds.midX-target.midX).rounded(),y:(bounds.midY-target.midY).rounded())
        return (factor,target,offset)
    }
    static func render(_ input:CIImage, to bounds:CGRect, quality:Bool, sharp:Double) -> CIImage {
        let (factor,target,offset) = layout(input.extent,bounds)
        var image = input.clampedToExtent()
        if quality && abs(factor-1) > 0.001 {
            // Fixed spatial filter: no future frames or temporal buffering.
            image = image.applyingFilter("CILanczosScaleTransform",parameters:[kCIInputScaleKey:factor,kCIInputAspectRatioKey:1.0])
        } else {
            image = image.transformed(by:CGAffineTransform(scaleX:factor,y:factor))
        }
        if sharp > 0 {
            image = image.applyingFilter("CISharpenLuminance",parameters:[kCIInputSharpnessKey:sharp,kCIInputRadiusKey:min(2.0,max(1.0,factor*0.75))])
        }
        return image.cropped(to:target).transformed(by:offset).composited(over:CIImage(color:.black)).cropped(to:bounds)
    }
}

enum FramePNG {
    static func encode(_ frame:CVPixelBuffer) -> Data? {
        guard let space = CGColorSpace(name:CGColorSpace.sRGB) else {return nil}
        return CIContext(options:[.cacheIntermediates:false]).pngRepresentation(
            of:CIImage(cvPixelBuffer:frame),format:.RGBA8,colorSpace:space)
    }
}
