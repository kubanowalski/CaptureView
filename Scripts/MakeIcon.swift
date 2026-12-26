import Foundation
import ImageIO

// Build PNG-backed Finder and Retina representations without requiring a GUI session.
let input = URL(fileURLWithPath:CommandLine.arguments[1])
let output = URL(fileURLWithPath:CommandLine.arguments[2])
guard let image = CGImageSourceCreateWithURL(input as CFURL,nil) else {fatalError("Cannot load icon master")}
let sizes = [("icp4",16),("icp5",32),("ic07",128),("ic08",256),("ic09",512),
             ("ic11",32),("ic12",64),("ic13",256),("ic14",512),("ic10",1024)]
func chunk(_ code:String,_ data:Data) -> Data {
    var count = UInt32(data.count+8).bigEndian
    return Data(code.utf8)+Data(bytes:&count,count:4)+data
}
var representations = Data()
for (code,size) in sizes {
    let opts = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceThumbnailMaxPixelSize:size] as CFDictionary
    let png = NSMutableData()
    guard let bitmap = CGImageSourceCreateThumbnailAtIndex(image,0,opts),
          bitmap.width == size,bitmap.height == size,
          let dest = CGImageDestinationCreateWithData(png,"public.png" as CFString,1,nil)
        else {fatalError("Invalid icon at \(size) px")}
    CGImageDestinationAddImage(dest,bitmap,nil)
    precondition(CGImageDestinationFinalize(dest))
    representations.append(chunk(code,png as Data))
}
try chunk("icns",representations).write(to:output,options:.atomic)
guard let packed = CGImageSourceCreateWithURL(output as CFURL,nil),
      CGImageSourceCreateImageAtIndex(packed,0,nil) != nil else {fatalError("Cannot decode ICNS")}
