import AppKit
let image=NSImage(size:NSSize(width:1024,height:1024))
image.lockFocus()
let bg=NSBezierPath(roundedRect:.init(x:85,y:85,width:854,height:854),xRadius:190,yRadius:190)
NSGradient(starting:NSColor(srgbRed:0.02,green:0.22,blue:0.25,alpha:1),ending:NSColor(srgbRed:0.08,green:0.69,blue:0.60,alpha:1))!.draw(in:bg,angle:70)
let bright=NSColor(srgbRed:0.62,green:1,blue:0.85,alpha:1)
func bar(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:NSColor){
    color.setFill()
    NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:CGFloat(h/2),yRadius:CGFloat(h/2)).fill()
}
NSColor.white.withAlphaComponent(0.55).setFill()
NSRect(x:288,y:308,width:16,height:407).fill()
for (n,y) in [710,512,314].enumerated(){
    let c=n==1 ? bright:NSColor.white
    let r=n==1 ? 54:39
    c.setFill()
    NSBezierPath(ovalIn:NSRect(x:296-r,y:y-r,width:r*2,height:r*2)).fill()
    bar(424,y-26,n==2 ? 217:343,52,c)
}
image.unlockFocus()
try! NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"App1024.png"))
