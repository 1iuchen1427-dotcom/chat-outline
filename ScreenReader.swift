import Cocoa
import Vision
import ScreenCaptureKit

struct Line {
    var text:String
    let box:CGRect
    var key:String {
        String(text.lowercased().unicodeScalars.filter{CharacterSet.alphanumerics.contains($0)}.prefix(90).map(Character.init))
    }
}
enum ScreenError:Error { case switched,permission,noWindow,blank }
func readLines(_ image:CGImage, in frame:CGRect) throws -> [Line] {
    let request=VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages=["zh-Hans","en-US"]
    request.usesLanguageCorrection=true
    request.minimumTextHeight=0.007
    try VNImageRequestHandler(cgImage:image,options:[:]).perform([request])
    var lines=[Line]()
    for observation in request.results ?? [] {
        guard let match=observation.topCandidates(1).first,match.confidence>=0.25 else{continue}
        let b=observation.boundingBox
        let r=CGRect(x:frame.minX+b.minX*frame.width,y:frame.minY+(1-b.maxY)*frame.height,width:b.width*frame.width,height:b.height*frame.height)
        let line=Line(text:clean(match.string),box:r)
        guard line.key.count>=3,!["chatgpt","askanything","询问任何问题","share","分享","复制","工具","思考中"].contains(line.key) else{continue}
        lines.append(line)
    }
    return lines.sorted{ $0.box.minY<$1.box.minY }
}
func windowLines(_ s:Snapshot) async throws -> [Line]{
    guard sameChat(s),let w=rect(s.win) else{throw ScreenError.switched}
    guard CGPreflightScreenCaptureAccess() else{throw ScreenError.permission}
    let available=try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
    let matches=available.windows.filter{cw in
        let r=cw.frame
        return cw.owningApplication?.processID==s.pid && cw.windowLayer==0 && abs(r.minX-w.minX)<6 && abs(r.minY-w.minY)<6 && abs(r.width-w.width)<6 && abs(r.height-w.height)<6
    }
    guard matches.count==1,let win=matches.first,sameChat(s) else{throw ScreenError.noWindow}
    let filter=SCContentFilter(desktopIndependentWindow:win)
    let cfg=SCStreamConfiguration()
    cfg.showsCursor=false;cfg.ignoreShadowsSingleWindow=true
    let offset:CGFloat = w.width>900 ? min(245,w.width*0.21):(w.width>720 ? 100:12)
    let margin=min(130,w.height*0.22)
    let crop=CGRect(x:offset,y:min(76,w.height*0.14),width:w.width-offset-12,height:w.height-margin-min(76,w.height*0.14))
    guard crop.width>100 && crop.height>60 else{throw ScreenError.blank}
    cfg.sourceRect=crop;cfg.width=Int(crop.width*2);cfg.height=Int(crop.height*2)
    let image=try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:cfg)
    guard sameChat(s),rect(s.win)==w else{throw ScreenError.switched}
    return try readLines(image,in:crop.offsetBy(dx:w.minX,dy:w.minY))
}
struct LineIndex {
    var lines=[Line]()
    var visible=[Line]()
    var entries:[Entry] {
        lines.enumerated().map{i,l in
            let sentence=lines[i..<min(i+3,lines.count)].map{$0.text}.joined(separator:" ")
            return Entry(id:i,group:i+1,part:false,title:String(l.text.prefix(78)),preview:sentence,key:l.key,targets:[Bit(.text,l.text)])
        }
    }
    mutating func update(_ frame:[Line],up:Bool=false){
        var seen=Set<String>()
        let page=frame.filter{seen.insert($0.key).inserted}
        guard !page.isEmpty else{return}
        visible=page
        var pos=up ? 0:lines.count
        if let anchor=page.firstIndex(where:{line in lines.contains{$0.key==line.key}}),
           let old=lines.firstIndex(where:{$0.key==page[anchor].key}){
            pos=old
        }
        for l in page {
            if let i=lines.firstIndex(where:{$0.key==l.key}) {lines[i]=l;pos=i+1}
            else {lines.insert(l,at:min(pos,lines.count));pos+=1}
        }
        if lines.count>650 {lines=Array(up ? lines.prefix(650):lines.suffix(650))}
    }
}
func scrollPage(_ s:Snapshot,up:Bool) ->Bool {
    guard sameChat(s),let w=rect(s.win),w.height>260 else{return false}
    let amount=Int32(max(70,min(620,(w.height-195)*0.60)))
    guard let event=CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:1,wheel1:up ? amount:-amount,wheel2:0,wheel3:0) else{return false}
    event.location=CGPoint(x:w.midX+0.04*w.width,y:w.midY)
    event.postToPid(s.pid)
    return true
}
