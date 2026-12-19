import AppKit

// Resolution-independent app badge drawn from page and text shapes.
func draw(_ pixels:Int,_ url:URL) throws{
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
    defer{NSGraphicsContext.restoreGraphicsState()}
    let scale=CGFloat(pixels)/1024
    NSGraphicsContext.current!.cgContext.scaleBy(x:scale,y:scale)
    func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat)->NSBezierPath{
        NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:radius,yRadius:radius)
    }
    func color(_ hex:Int)->NSColor{
        NSColor(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
    }
    let badge=rect(100,100,824,824,188)
    NSGraphicsContext.saveGraphicsState()
    let sh=NSShadow();sh.shadowColor=NSColor.black.withAlphaComponent(0.24);sh.shadowBlurRadius=21;sh.shadowOffset=CGSize(width:0,height:-11);sh.set()
    color(0x135954).setFill();badge.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting:color(0x249280),ending:color(0x073934))!.draw(in:badge,angle:-68)
    color(0x79b6a7).setStroke();badge.lineWidth=4;badge.stroke()
    let lower=rect(344,229,398,506,44)
    color(0x9ed4bb).setFill();lower.fill()
    let page=rect(282,281,398,506,44)
    color(0x126456).setStroke();page.lineWidth=22;page.stroke()
    NSGradient(starting:color(0xfffdf2),ending:color(0xe1eee6))!.draw(in:page,angle:-80)
    color(0x125d53).setFill()
    rect(362,383,54,302,12).fill();rect(362,635,235,50,10).fill();rect(362,513,181,47,10).fill()
    color(0xf9b94f).setFill()
    let flag=NSBezierPath();flag.move(to:NSPoint(x:523,y:445))
    for p in [CGPoint(x:612,y:445),CGPoint(x:612,y:242),CGPoint(x:568,y:280),CGPoint(x:523,y:242)]{flag.line(to:p)}
    flag.close();flag.fill()
    try rep.representation(using:.png,properties:[:])!.write(to:url)
}
let dir=URL(fileURLWithPath:"Assets/Folio.iconset")
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
for n in [16,32,128,256,512]{
    try draw(n,dir.appendingPathComponent("icon_\(n)x\(n).png"))
    try draw(n*2,dir.appendingPathComponent("icon_\(n)x\(n)@2x.png"))
}
