import AppKit

let folder=URL(fileURLWithPath:CommandLine.arguments[1])
for size in [16,32,128,256,512] {
    for density in 1...2 {
        let px=size*density
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
        let c=NSGraphicsContext.current!.cgContext
        c.scaleBy(x:CGFloat(px)/1024,y:CGFloat(px)/1024)
        let box=NSBezierPath(roundedRect:NSRect(x:87,y:90,width:850,height:850),xRadius:193,yRadius:193)
        let a=NSColor(srgbRed:0.045,green:0.085,blue:0.094,alpha:1)
        let b=NSColor(srgbRed:0.09,green:0.24,blue:0.21,alpha:1)
        NSGradient(starting:a,ending:b)!.draw(in:box,angle:75)
        NSColor(white:1,alpha:0.17).setStroke()
        box.lineWidth=4;box.stroke()
        NSColor(srgbRed:0.51,green:0.95,blue:0.78,alpha:1).setStroke()
        for y in [690,500] {
            let v=NSBezierPath()
            v.move(to:NSPoint(x:302,y:y));v.line(to:NSPoint(x:512,y:y-142))
            v.line(to:NSPoint(x:722,y:y));v.lineWidth=76;v.lineCapStyle = .round;v.lineJoinStyle = .round
            v.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
        let suffix = density==2 ? "@2x":""
        let target=folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try rep.representation(using:.png,properties:[:])!.write(to:target)
    }
}
