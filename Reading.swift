import Cocoa
import ApplicationServices

struct ReadingPoint {
    var key:String
    var y:CGFloat
}

enum Reading {
    // Keep one reading line for AX and OCR. The title bar and the message field are outside it.
    static func viewport(_ frame:CGRect)->CGRect {
        let top=min(76,frame.height*0.14)
        let bottom=min(130,frame.height*0.22)
        return CGRect(x:frame.minX,y:frame.minY+top,width:frame.width,height:max(1,frame.height-top-bottom))
    }
    static func locate(_ count:Int, in box:CGRect, previous:String?, pinned:ReadingPoint?,
                       sample:(Int)->ReadingPoint?)->ReadingPoint? {
        guard count>0,box.height>0 else{return nil}
        let line=box.minY+box.height*0.35
        var cache=[Int:ReadingPoint](), tried=Set<Int>()
        func at(_ n:Int)->ReadingPoint?{
            guard n>=0,n<count else{return nil}
            if tried.insert(n).inserted,let x=sample(n),x.y.isFinite {cache[n]=x}
            return cache[n]
        }
        // The order is chronological. Bracket the reading line, then inspect neighbours.
        var lo=0, hi=count
        while lo<hi {
            let mid=(lo+hi)/2
            var i=mid
            if at(i)==nil {
                for d in 1...3 {
                    if mid+d<hi && at(mid+d) != nil {i=mid+d;break}
                    if mid-d>=lo && at(mid-d) != nil {i=mid-d;break}
                }
            }
            guard let p=at(i) else{break}
            if p.y<=line {lo=i+1} else {hi=i}
        }
        for i in max(0,lo-3)..<min(count,lo+4) {_=at(i)}
        if lo<hi || count<12 {
            for i in stride(from:0,to:count,by:max(1,count/20)) {_=at(i)}
        }
        let points=cache.keys.sorted().compactMap{cache[$0]}
        if let p=pinned,let current=points.first(where:{$0.key==p.key}),abs(current.y-p.y)<4,
           current.y>=box.minY-20,current.y<=box.maxY{return current}
        // A small deadband avoids switching twice at a heading during trackpad bounce.
        let before=points.last(where:{$0.y<=line})
        let next=points.first(where:{$0.y>line && $0.y<box.maxY})
        if let old=previous,let n=next,n.key==old,n.y-line<7{return n}
        if let candidate=before,let old=previous,candidate.key != old,line-candidate.y<7,
           let oldPoint=points.last(where:{$0.key==old && $0.y<candidate.y}),
           points.last(where:{$0.y<candidate.y})?.key==old {return oldPoint}
        return before ?? next
    }
    static func section(_ snapshot:Snapshot,frame:CGRect,previous:String?,pin:ReadingPoint?)->(ReadingPoint?,ReadingPoint?) {
        let entries=snapshot.outline.entries
        let box=viewport(frame)
        let start=ProcessInfo.processInfo.systemUptime
        func reference(_ i:Int)->ReadingPoint?{
            if ProcessInfo.processInfo.systemUptime-start>0.24{return nil}
            let entry=entries[i]
            for t in entry.targets.prefix(3){
                guard let el=t.ref,let r=rect(el),r.midX>=frame.minX,r.midX<=frame.maxX else{continue}
                return ReadingPoint(key:entry.key,y:r.minY)
            }
            return nil
        }
        if let pin=pin,let i=entries.firstIndex(where:{$0.key==pin.key}),let p=reference(i),
           abs(p.y-pin.y)<4, p.y>=box.minY-20, p.y<=box.maxY {return (p,pin)}
        return (locate(entries.count,in:box,previous:previous,pinned:nil,sample:reference),nil)
    }
    static func popupFrame(panel:CGRect,mouse:CGPoint,area:CGRect,size:CGSize)->CGRect{
        let gap:CGFloat=9
        let left=panel.minX-area.minX,right=area.maxX-panel.maxX
        let x=left>=size.width+gap || left>=right ? panel.minX-size.width-gap:panel.maxX+gap
        let y=mouse.y-size.height/2
        return CGRect(x:max(area.minX,min(x,area.maxX-size.width)),y:max(area.minY,min(y,area.maxY-size.height)),width:size.width,height:size.height).integral
    }
}
