import Cocoa
import ApplicationServices

func sameChat(_ s:Snapshot)->Bool{
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == s.pid,
          let run=NSRunningApplication(processIdentifier:s.pid),bundleIDs.contains(run.bundleIdentifier ?? ""),
          let win=getWindow(AXUIElementCreateApplication(s.pid)),CFEqual(win,s.win) else{return false}
    return ((attr(win,"AXTitle") as? String) ?? "")==s.title
}
func distance(_ y:CGFloat,within box:CGRect)->CGFloat {
    if y>=box.minY && y<=box.maxY {return 0}
    return y - box.minY - min(72,box.height*0.2)
}
enum JumpResult {case ok(CGRect),changed,unavailable}
func jump(_ entry:Entry,in s:Snapshot)->JumpResult{
    guard sameChat(s),let window=rect(s.win) else{return .changed}
    let box=window.insetBy(dx:10,dy:min(92,window.height*0.18)).insetBy(dx:0,dy:6)
    for bit in entry.targets.prefix(2) {
        guard let el=bit.ref,let role=attr(el,"AXRole") as? String else{continue}
        if role=="AXStaticText",let current=attr(el,"AXValue") as? String, !clean(current).hasPrefix(String(bit.text.prefix(32))){continue}
        var target:AXUIElement?=el
        for _ in 0..<3 {
            guard let object=target, sameChat(s) else{break}
            if AXUIElementPerformAction(object,"AXScrollToVisible" as CFString) == .success {
                Thread.sleep(forTimeInterval:0.16)
                if let r=rect(el),r.midX>box.minX,r.midX<box.maxX,distance(r.minY,within:box)==0{return .ok(r)}
            }
            target=element(attr(object,"AXParent"))
            if let parent=target,let r=rect(parent),r.height>window.height {break}
        }
        // Scoped wheel fallback only on a deliberate click. No keystrokes, clipboard or cursor movement.
        var old:CGFloat?,stuck=0
        for _ in 0..<16 {
            guard sameChat(s),let r=rect(el),r.midX>=box.minX,r.midX<=box.maxX,rect(s.win)==window else{break}
            let d=distance(r.minY,within:box)
            if d==0{return .ok(r)}
            if let last=old,abs(last-d)<1{stuck+=1}else{stuck=0}
            if stuck>=2 || abs(d)>1000000 {break}
            old=d
            let dy=Int32(max(-2600,min(2600,-d)))
            guard let e=CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:1,wheel1:dy,wheel2:0,wheel3:0) else{break}
            e.location=CGPoint(x: min(box.maxX-26,max(box.minX+26,r.midX)),y:box.midY)
            e.postToPid(s.pid)
            Thread.sleep(forTimeInterval:0.105)
        }
    }
    return .unavailable
}
