import AppKit
@main struct ScreenTest {
 static func main()throws{
    let _=NSApplication.shared
    let img=NSImage(size:CGSize(width:1300,height:760))
    img.lockFocus()
    NSColor.white.setFill();NSRect(x:0,y:0,width:1300,height:760).fill()
    for (n,t) in ["学习笔记 第一章","什么是反向传播","Data and Models","梯度下降的计算过程"].enumerated(){
      (t as NSString).draw(at:CGPoint(x:90,y:620-n*130),withAttributes:[.font:NSFont.systemFont(ofSize:48),.foregroundColor:NSColor.black])
    }
    img.unlockFocus()
    let lines=try readLines(img.cgImage(forProposedRect:nil,context:nil,hints:nil)!,in:CGRect(x:50,y:70,width:650,height:380))
    print(lines.map{$0.text})
    precondition(lines.count>=3 && lines.contains{$0.key.contains("反向传播")} && lines.first!.box.minY>70)
    var index=LineIndex()
    index.update(Array(lines.dropFirst()))
    index.update(Array(lines.prefix(2)),up:true)
    precondition(index.entries.count==lines.count && index.entries[0].key==lines[0].key)
    print("PASS: synthetic Chinese/English OCR, coordinates, overlap, deduplication")
 }
}
