import SwiftUI
import ApplicationServices
final class Model:ObservableObject {
    @Published var trusted=AXIsProcessTrusted()
    @Published var entries=[Entry]()
    @Published var compact=false
    @Published var onlyStars=false
    @Published var stars=Set<String>()
    @Published var selected:String?
    @Published var previous:String?
    @Published var filter=""
    @Published var status="等待 ChatGPT"
    @Published var note=""
    @Published var pending=false
    @Published var info=false
    @Published var blocks=false
    @Published var left=false
    @Published var detected=false
    @Published var limited=false
    @Published var debug="等待窗口"
    @Published var preview:String?
    @Published var hovered:String?
    @Published var follow=true
    @Published var scrollRequest=0
    var popup:((Entry?)->Void)?
    var pointerInList=false
    var deferredReveal=false
    var lockedPoint:ReadingPoint?
    var readingBusy=false
    var motionVersion=0
    var readingQueue=DispatchQueue(label:"local.reading.position",qos:.userInitiated)
    @Published var ocr=false
    @Published var ocrBusy=false
    @Published var needsCapture=false
    var pageIndex=LineIndex()
    var generation=0
    var force=false
    var move:(()->Void)?
    var flash:((CGRect)->Void)?
    var running=true
    private let worker=DispatchQueue(label:"local.reading.navigation",qos:.userInitiated)
    private let reader=AXReader()
    var snapshot:Snapshot?
    var lastScan=Date.distantPast
    var scanning=false
    var lastNotice=Date.distantPast
    var matching:[Entry]{
        let term=filter.trimmingCharacters(in:.whitespacesAndNewlines)
        return entries.filter{ e in
            (!onlyStars || stars.contains(e.key)) && (term.isEmpty || e.title.localizedCaseInsensitiveContains(term) || e.preview.localizedCaseInsensitiveContains(term))
        }
    }
    func permission(){
        let options=["AXTrustedCheckOptionPrompt":true] as CFDictionary
        _=AXIsProcessTrustedWithOptions(options)
        if let u=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"){NSWorkspace.shared.open(u)}
    }
    func requestReveal(){
        if pointerInList {deferredReveal=true;return}
        deferredReveal=false;scrollRequest &+= 1
    }
    func listHover(_ value:Bool){
        pointerInList=value
        if !value {
            clearHover()
            if deferredReveal {requestReveal()}
        }
    }
    func clearHover(){
        if hovered != nil {hovered=nil}
        if preview != nil {preview=nil}
        popup?(nil)
    }
    func hover(_ entry:Entry,inside:Bool){
        if inside {
            guard hovered != entry.key else{return}
            hovered=entry.key
            if compact {popup?(entry)} else {preview=entry.preview}
        }else if hovered==entry.key {clearHover()}
    }
    func changeFollow(){
        follow.toggle()
        lockedPoint=nil;motionVersion &+= 1
        if follow {requestReveal();lastScan=Date.distantPast}
        else {deferredReveal=false}
    }
    func indicate(_ location:ReadingPoint?){
        guard follow,let point=location,selected != point.key,entries.contains(where:{$0.key==point.key}) else{return}
        selected=point.key;requestReveal()
    }
    func observePosition(){
        guard running,detected,trusted,follow,!pending,!readingBusy,!ocr,let s=snapshot,
              !s.outline.entries.isEmpty else{return}
        let version=motionVersion,old=selected,pin=lockedPoint
        readingBusy=true
        readingQueue.async{ [weak self] in
            var result:(ReadingPoint?,ReadingPoint?)=(nil,nil)
            if sameChat(s),let f=rect(s.win) {result=Reading.section(s,frame:f,previous:old,pin:pin)}
            let read=result
            DispatchQueue.main.async{
                guard let self=self else{return}
                self.readingBusy=false
                guard self.motionVersion==version,self.running,self.trusted,self.detected,!self.ocr,!self.pending,
                      self.snapshot?.pid==s.pid, self.snapshot?.title==s.title else{return}
                self.lockedPoint=read.1
                self.indicate(read.0)
            }
        }
    }
    func reset(){
        clearHover();pointerInList=false;deferredReveal=false;lockedPoint=nil;motionVersion &+= 1
        generation+=1;ocr=false;ocrBusy=false;pageIndex=LineIndex();needsCapture=false
        entries=[];stars=[];previous=nil;selected=nil;filter="";onlyStars=false;note="";preview=nil
    }
    func refresh(){force=true;lastScan=Date.distantPast;note="正在读取当前窗口…";lastNotice=Date();move?()}
    func scan(_ pid:pid_t){
        guard !scanning && !pending && Date().timeIntervalSince(lastScan) > (ocr && follow ? 1.0:3.3) else{return}
        if ocr,let s=snapshot {
            if sameChat(s) && !ocrBusy {scanPage(s)}
            return
        }
        let retry=force;force=false
        scanning=true
        worker.async{ [weak self] in
            guard let self=self else{return}
            let snap=self.reader.read(pid,force:retry)
            DispatchQueue.main.async{
                self.scanning=false
                guard self.running && self.detected && !self.ocr else{return}
                self.lastScan=Date()
                guard self.trusted,let s=snap else{
                    self.snapshot=nil;self.reset();self.status="等待可读取的窗口";self.debug="窗口暂不可用";self.move?();return
                }
                let old=self.snapshot
                let fresh=s.outline.entries
                let oldHead=old?.outline.entries.first?.key
                let changed=old?.pid != s.pid || old?.title != s.title || old.map{!CFEqual($0.win,s.win)} == true || (oldHead != nil && oldHead != fresh.first?.key)
                if changed {self.reset()}
                self.snapshot=s
                if changed || self.entries.map({$0.key}) != fresh.map({$0.key}) || self.entries.map({$0.preview}) != fresh.map({$0.preview}) { self.entries=fresh;self.checkHover() }
                self.blocks=s.outline.isBlocks;self.limited=s.limited
                self.debug="已检查 \(s.nodes) 个界面元素 · \(fresh.count) 个入口\n"+s.stats
                self.status=s.limited ? "已到本轮读取上限" : (fresh.isEmpty ? (s.webCount==0 ? "只读到窗口外层，可用文字识别":"未读到正文，可用文字识别"):"仅索引窗口已加载的文字")
                if self.note.hasPrefix("正在读取") {self.note=""}
                self.move?()
            }
        }
    }
    func checkHover(){
        if let key=hovered {
            if let entry=entries.first(where:{$0.key==key}) {
                if compact {popup?(entry)} else {preview=entry.preview}
            }else{clearHover()}
        }
    }
    func pick(_ e:Entry){
        motionVersion &+= 1
        clearHover()
        if ocr,let s=snapshot {scanPage(s,target:e);return}
        guard !pending,let s=snapshot,let fresh=s.outline.entries.first(where:{$0.key==e.key}) else{return}
        note="正在定位…";pending=true;preview=nil
        worker.async {
            let outcome=jump(fresh,in:s)
            DispatchQueue.main.async {
                self.pending=false
                guard self.snapshot?.pid==s.pid else{return}
                self.lastNotice=Date()
                switch outcome {
                case .ok(let spot):
                    if sameChat(s){self.flash?(spot)}
                    if self.selected != e.key {self.previous=self.selected}
                    self.lockedPoint=ReadingPoint(key:e.key,y:spot.minY);self.selected=e.key;self.requestReveal();self.note="已在原窗口定位"
                case .changed:
                    self.note="请先点回原对话再试";self.lastScan=Date.distantPast
                case .unavailable:
                    self.note="未能定位 · 可从右键菜单复制短句";self.lastScan=Date.distantPast
                }
            }
        }
    }
    func bookmark(_ e:Entry){if stars.contains(e.key){stars.remove(e.key)}else{stars.insert(e.key)}}
    func copyQuote(_ e:Entry){
        guard let b=e.targets.first else{return}
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(String(b.text.prefix(32)),forType:.string)
        note="短句已复制，可在聊天中按 ⌘F 查找";lastNotice=Date()
    }
    func toggle(){listHover(false);compact.toggle();move?()}
}

extension Model {
    func captureSettings(){
        if let u=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){NSWorkspace.shared.open(u)}
    }
    func enableOCR(){
        guard let s=snapshot,detected else{return}
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            needsCapture=true;status="请允许屏幕录制后重新打开";return
        }
        reset();ocr=true;blocks=true;info=false
        scanPage(s)
    }
    func disableOCR(){
        reset();info=false;status="正在重新连接正文";lastScan=Date.distantPast;force=true
    }
    func scanPage(_ s:Snapshot,target:Entry?=nil,more:Bool=false) {
        guard ocr,(!ocrBusy || target != nil || more),sameChat(s) else{return}
        generation+=1
        let ticket=generation
        let priorStatus=status
        ocrBusy=true;lastScan=Date()
        if target != nil || more || entries.isEmpty {note="";status=more ? "向上读取中…":(target != nil ? "寻找原文…":"正在识别当前画面…")}
        else {status=priorStatus}
        Task { @MainActor in
            defer {if ticket==self.generation{self.ocrBusy=false;self.lastScan=Date()}}
            do{
                var up=more
                var before=[String]()
                var jumps=0
                let limit=more ? 5:(target == nil ? 0:10)
                while ticket==self.generation && self.ocr && sameChat(s) {
                    let page=try await windowLines(s)
                    guard ticket==self.generation && self.ocr && sameChat(s) else{return}
                    if page.isEmpty {throw ScreenError.blank}
                    let keys=page.map{$0.key}
                    self.pageIndex.update(page,up:up)
                    let rows=self.pageIndex.entries
                    if rows.map({$0.key}) != self.entries.map({$0.key}) || rows.map({$0.preview}) != self.entries.map({$0.preview}) {self.entries=rows;self.checkHover()}
                    if target==nil, self.follow,let bounds=rect(s.win) {
                        if let pin=self.lockedPoint,!page.contains(where:{$0.key==pin.key && abs($0.box.minY-pin.y)<4}){self.lockedPoint=nil}
                        self.indicate(Reading.locate(page.count,in:Reading.viewport(bounds),previous:self.selected,pinned:self.lockedPoint){i in
                            ReadingPoint(key:page[i].key,y:page[i].box.minY)
                        })
                    }
                    self.status="本机识别 · 仅记录已显示的行"
                    if let e=target {
                        if let hit=page.first(where:{$0.key==e.key}){
                            if self.selected != e.key {self.previous=self.selected}
                            self.lockedPoint=ReadingPoint(key:e.key,y:hit.box.minY);self.selected=e.key;self.requestReveal();self.flash?(hit.box);self.status="已定位到识别行"
                            return
                        }
                        if jumps==0,let here=self.entries.firstIndex(where:{$0.key==keys[0]}),let goal=self.entries.firstIndex(where:{$0.key==e.key}) {up=goal<here}
                    }
                    guard jumps<limit,before != keys,scrollPage(s,up:up) else{break}
                    jumps+=1;before=keys
                    self.status=more ? "向上读取 \(jumps) / 5":"查找原文 \(jumps) / 10"
                    try await Task.sleep(nanoseconds:470_000_000)
                }
                if ticket==self.generation && target != nil {self.status="未找到相同行，可右键复制短句"}
            }catch{
                guard ticket==self.generation else{return}
                switch error {
                case ScreenError.permission:self.status="请开启屏幕录制权限"
                case ScreenError.noWindow:self.status="未找到唯一的前台聊天窗口"
                case ScreenError.switched:self.status="窗口已变化，等待重试"
                case ScreenError.blank:self.status="当前画面没有清晰文字"
                default:self.status="识别失败 · 系统错误 \((error as NSError).code)"
                }
            }
        }
    }
}
