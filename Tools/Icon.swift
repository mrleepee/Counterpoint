import AppKit
let root=URL(fileURLWithPath:"build/Counterpoint.iconset")
try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
func icon(_ n:Int)->Data {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
    let ctx=NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    let box=NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:187,yRadius:187)
    ctx.saveGState()
    ctx.setShadow(offset:CGSize(width:0,height:-14),blur:26,color:NSColor.black.withAlphaComponent(0.48).cgColor)
    NSColor.black.setFill();box.fill();ctx.restoreGState()
    NSGradient(starting:NSColor(srgbRed:0.17,green:0.19,blue:0.26,alpha:1),ending:NSColor(srgbRed:0.035,green:0.045,blue:0.075,alpha:1))!.draw(in:box,angle:-75)
    NSColor.white.withAlphaComponent(0.2).setStroke();box.lineWidth=5;box.stroke()
    let lime=NSColor(srgbRed:0.78,green:0.98,blue:0.38,alpha:1)
    let ice=NSColor(srgbRed:0.43,green:0.78,blue:1,alpha:1)
    for (j,h) in [132,302,510,324,176,362,478,266,124].enumerated() {
        let x=512+(j-4)*72
        let path=NSBezierPath(roundedRect:NSRect(x:x-25,y:512-h/2,width:50,height:h),xRadius:25,yRadius:25)
        (j<4 ? lime:j==4 ? NSColor.white:ice).setFill();path.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using:.png,properties:[:])!
}
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let suffix=scale==2 ? "@2x":""
        try icon(size*scale).write(to:root.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
func chunk(_ tag:String,_ data:Data)->Data {
    var length=UInt32(data.count+8).bigEndian
    return Data(tag.utf8)+withUnsafeBytes(of:&length){Data($0)}+data
}
var images=Data()
for (id,n) in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),("ic09",512),("ic10",1024),("ic11",32),("ic12",64),("ic13",256),("ic14",512)] {
    images+=chunk(id,icon(n))
}
let file=URL(fileURLWithPath:"Counterpoint.icns")
try chunk("icns",images).write(to:file,options:.atomic)
precondition(NSImage(contentsOf:file) != nil)
