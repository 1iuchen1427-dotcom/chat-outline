import SwiftUI
import AppKit

class Floating:NSPanel {
    override var canBecomeKey:Bool {true}
    override var canBecomeMain:Bool {false}
}
final class Controller:NSObject,NSApplicationDelegate{
    let m=Model()
    var panel:Floating!
    var status:NSStatusItem!
    var timer:Timer?
    var show=true,first=true
    var glow:NSPanel?
    var tip:NSPanel?
    var tipKey:String?
    var displayTimer:Timer?
    var screenBox:CGRect?
    func applicationDidFinishLaunching(_ notification:Notification){
        let rect=NSRect(x:0,y:0,width:340,height:420)
        panel=Floating(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.hidesOnDeactivate=false;panel.acceptsMouseMovedEvents=true
        panel.title="对话导航"
        panel.level = .floating
        panel.hasShadow=true;panel.isOpaque=false;panel.backgroundColor = .clear
        panel.isReleasedWhenClosed=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.isMovableByWindowBackground=true;panel.becomesKeyOnlyIfNeeded=true
        panel.isExcludedFromWindowsMenu=true
        let host=NSHostingView(rootView:Sidebar(m:m))
        host.sizingOptions=[]
        panel.contentView=host
        panel.center()
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image=NSImage(systemSymbolName:"list.bullet.rectangle",accessibilityDescription:"对话导航")
        status.button?.toolTip="对话导航"
        let menu=NSMenu()
        for (title,action) in [("显示并刷新",#selector(restore)),("暂停并隐藏",#selector(hide)),("展开或收起",#selector(toggle)),("退出对话导航",#selector(stop))]{
            let item=NSMenuItem(title:title,action:action,keyEquivalent:"")
            item.target=self;menu.addItem(item)
        }
        status.menu=menu
        m.popup={ [weak self] row in self?.displayPreview(row) }
        m.flash={ [weak self] r in self?.highlight(r) }
        m.move={ [weak self] in self?.position() }
        tick()
        displayTimer=Timer.scheduledTimer(withTimeInterval:0.28,repeats:true){[weak self] _ in
            guard let self=self,self.show,self.panel.isVisible else{return}
            if self.tip?.isVisible == true && !self.panel.frame.contains(NSEvent.mouseLocation){self.m.listHover(false)}
            self.m.observePosition()
        }
        timer=Timer.scheduledTimer(withTimeInterval:0.55,repeats:true){[weak self] _ in self?.tick()}
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{restore();return true}
    @objc func restore(){m.listHover(false);show=true;m.running=true;m.compact=false;first=true;m.refresh();tick()}
    @objc func hide(){show=false;m.running=false;m.detected=false;panel.orderOut(nil);m.reset();m.snapshot=nil}
    @objc func toggle(){show=true;m.running=true;m.toggle();tick()}
    @objc func stop(){NSApp.terminate(nil)}
    func tick(){
        guard show else{return}
        if Date().timeIntervalSince(m.lastNotice)>6 && !m.pending && !m.note.isEmpty {m.note=""}
        let auth=AXIsProcessTrusted()
        if m.trusted != auth{m.trusted=auth;m.reset();m.snapshot=nil;m.compact=false;first=true}
        if !auth {
            if first{panel.setContentSize(.init(width:350,height:454));panel.center();panel.orderFrontRegardless();first=false}
            return
        }
        let front=NSWorkspace.shared.frontmostApplication
        guard let running=front,bundleIDs.contains(running.bundleIdentifier ?? "") else{
            if m.detected{m.listHover(false);panel.orderOut(nil);m.detected=false;if m.ocr{m.reset();m.snapshot=nil}}
            if first {
                m.snapshot=nil;m.reset();m.status="等待 ChatGPT"
                panel.setContentSize(.init(width:302,height:330));panel.center();panel.orderFrontRegardless();first=false
            }
            return
        }
        if !m.detected {m.detected=true;m.lastScan=Date.distantPast;m.status="正在读取当前窗口…";panel.orderOut(nil)}
        first=false
        let pid=running.processIdentifier
        if let s=m.snapshot, s.pid != pid {m.reset();m.snapshot=nil}
        if let s=m.snapshot, s.pid==pid{
            let ax=AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(ax,0.12)
            if let w=getWindow(ax),let r=rect(w) {
                if !CFEqual(s.win,w) || (attr(w,"AXTitle") as? String ?? "") != s.title {
                    m.snapshot=nil;m.reset();m.lastScan=Date.distantPast;panel.orderOut(nil)
                } else if screenBox != r {screenBox=r;position()}
            }
        }
        m.scan(pid)
    }
    func displayPreview(_ entry:Entry?){
        guard let e=entry,show,m.detected,m.compact,panel.isVisible,let screen=panel.screen,
              panel.frame.insetBy(dx:-3,dy:-3).contains(NSEvent.mouseLocation) else{
            tip?.orderOut(nil);tip?.contentView=nil;tipKey=nil;return
        }
        let stamp=e.key+"|"+String(e.group)+"|"+e.preview
        if tipKey==stamp && tip?.isVisible==true{return}
        let popup=tip ?? NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        popup.title="原文预览";popup.isOpaque=false;popup.backgroundColor = .clear;popup.hasShadow=true
        popup.ignoresMouseEvents=true;popup.level = .popUpMenu;popup.hidesOnDeactivate=false;popup.isReleasedWhenClosed=false
        popup.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        let view=NSHostingView(rootView:HoverCard(row:e,mode:m.ocr ? "识别行":(m.blocks ? "段落":"回答"),current:m.selected==e.key,starred:m.stars.contains(e.key)))
        let size=view.fittingSize
        let frame=Reading.popupFrame(panel:panel.frame,mouse:NSEvent.mouseLocation,area:screen.visibleFrame.insetBy(dx:7,dy:7),size:CGSize(width:300,height:ceil(size.height)))
        view.sizingOptions=[]
        popup.contentView=view;popup.setFrame(frame,display:true)
        popup.orderFrontRegardless()
        tip=popup;tipKey=stamp
    }
    func highlight(_ r:CGRect){
        guard let screen=NSScreen.screens.first else{return}
        glow?.orderOut(nil)
        let box=NSRect(x:r.minX-5,y:screen.frame.maxY-r.minY-min(34,r.height)-3,width:max(26,min(820,r.width+10)),height:min(34,r.height)+6)
        let w=NSPanel(contentRect:box,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        w.isOpaque=false;w.backgroundColor = .clear;w.ignoresMouseEvents=true;w.hasShadow=false
        w.level = .floating;w.hidesOnDeactivate=false;w.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        w.contentView=NSHostingView(rootView:RoundedRectangle(cornerRadius:6).fill(sea.opacity(0.16)).overlay(RoundedRectangle(cornerRadius:6).strokeBorder(sea.opacity(0.73),lineWidth:1.5)))
        glow=w;w.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline:.now()+1.15){ [weak w] in w?.orderOut(nil) }
    }
    func position(){
        guard show,m.trusted,m.detected,let front=NSWorkspace.shared.frontmostApplication,bundleIDs.contains(front.bundleIdentifier ?? "") else{return}
        guard let s=m.snapshot else{
            if !panel.isVisible && !m.scanning {
                panel.setContentSize(.init(width:298,height:340));panel.center();panel.orderFrontRegardless()
            }
            return
        }
        guard s.pid==front.processIdentifier,let primary=NSScreen.screens.first else{return}
        let r=rect(s.win) ?? s.frame
        screenBox=r
        let native=NSRect(x:r.minX,y:primary.frame.maxY-r.maxY,width:r.width,height:r.height)
        guard let scr=NSScreen.screens.max(by:{a,b in
            let x=a.frame.intersection(native),y=b.frame.intersection(native)
            return x.width*x.height<y.width*y.height
        }) else{return}
        let bounds=scr.visibleFrame.insetBy(dx:6,dy:6)
        let width:CGFloat=m.compact ? 38:280
        let height:CGFloat=min(bounds.height,max(310,min(native.height-96,m.compact ? 570:780)))
        let right=native.maxX+6, left=native.minX-width-6
        let x:CGFloat=m.left ? (left>=bounds.minX ? left:native.minX+6) : (right+width<=bounds.maxX ? right:native.maxX-width-6)
        let y=min(bounds.maxY-height,max(bounds.minY,native.midY-height/2))
        let f=NSRect(x:max(bounds.minX,min(bounds.maxX-width,x)),y:y,width:width,height:height).integral
        if panel.frame != f {m.listHover(false);panel.setFrame(f,display:true)}
        if !panel.isVisible{panel.orderFrontRegardless()}
    }
}
@main struct Launch {
    static func main(){
        let app=NSApplication.shared
        let ctrl=Controller()
        app.setActivationPolicy(.accessory)
        app.delegate=ctrl
        withExtendedLifetime(ctrl){app.run()}
    }
}
