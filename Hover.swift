import AppKit
import SwiftUI

struct HoverCard:View {
    let row:Entry
    let mode:String
    let current:Bool
    let starred:Bool
    var summary:String{
        let raw=row.preview
        if raw.hasPrefix(row.title) {return String(raw.dropFirst(row.title.count)).trimmingCharacters(in:.whitespacesAndNewlines)}
        return raw
    }
    var body:some View{
        VStack(alignment:.leading,spacing:8){
            HStack(spacing:6){
                Circle().fill(sea).frame(width:7,height:7)
                Text(mode+" "+String(format:"%02d",row.group)+(row.part ? "  ·  小节":"")).font(.system(size:12,weight:.semibold)).foregroundStyle(sea)
                Spacer()
                if current {Text("正在阅读").font(.system(size:11,weight:.medium)).foregroundStyle(.secondary)}
                if starred {Image(systemName:"star.fill").font(.system(size:12)).foregroundStyle(.orange)}
            }
            Text(row.title).font(.system(size:14,weight:.semibold)).lineLimit(2).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
            if !summary.isEmpty {
                Text(summary).font(.system(size:13)).foregroundStyle(.secondary).lineSpacing(3).lineLimit(5).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(.horizontal,15).padding(.vertical,13).frame(width:300,alignment:.leading)
        .background(RoundedRectangle(cornerRadius:14).fill(Color(nsColor:.windowBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Color.secondary.opacity(0.22)))
    }
}

// A non-activating floating panel does not have to become the key window for these events.
struct HoverSurface:NSViewRepresentable {
    let onChange:(Bool)->Void
    final class Target:NSView {
        var callback:((Bool)->Void)?
        private var area:NSTrackingArea?
        private var isInside=false
        override func hitTest(_ point:NSPoint)->NSView?{nil}
        override func updateTrackingAreas(){
            super.updateTrackingAreas()
            if let old=area{removeTrackingArea(old)}
            let a=NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.mouseMoved,.activeAlways,.inVisibleRect],owner:self,userInfo:nil)
            addTrackingArea(a);area=a
        }
        func report(_ b:Bool){if isInside != b{isInside=b;callback?(b)}}
        override func mouseEntered(with event:NSEvent){report(true)}
        override func mouseExited(with event:NSEvent){report(false)}
        override func mouseMoved(with event:NSEvent){report(true)}
    }
    func makeNSView(context:Context)->Target{
        let v=Target();v.callback=onChange;return v
    }
    func updateNSView(_ v:Target,context:Context){v.callback=onChange}
    static func dismantleNSView(_ v:Target,coordinator:()){
        let cb=v.callback;v.callback=nil
        DispatchQueue.main.async{cb?(false)}
    }
}
