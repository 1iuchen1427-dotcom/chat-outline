import Cocoa
import ApplicationServices
func attr(_ el:AXUIElement,_ name:String)->CFTypeRef?{
    var v:CFTypeRef?
    guard AXUIElementCopyAttributeValue(el,name as CFString,&v) == .success else{return nil}
    return v
}
func element(_ o:CFTypeRef?)->AXUIElement?{
    guard let x=o,CFGetTypeID(x)==AXUIElementGetTypeID() else{return nil}
    return (x as! AXUIElement)
}
func rect(_ e:AXUIElement)->CGRect?{
    guard let pos=attr(e,"AXPosition"),let size=attr(e,"AXSize"),CFGetTypeID(pos)==AXValueGetTypeID(),CFGetTypeID(size)==AXValueGetTypeID() else{return nil}
    var p=CGPoint.zero,s=CGSize.zero
    guard AXValueGetValue(pos as! AXValue,.cgPoint,&p), AXValueGetValue(size as! AXValue,.cgSize,&s),s.width>0,s.height>0 else{return nil}
    return CGRect(origin:p,size:s)
}
func getWindow(_ app:AXUIElement)->AXUIElement? {
    element(attr(app,"AXFocusedWindow")) ?? element(attr(app,"AXMainWindow"))
}
struct Snapshot {
    let pid:pid_t
    let win:AXUIElement
    let frame:CGRect
    let title:String
    let outline:Outline
    let limited:Bool
    let nodes:Int
    let stats:String
    let textCount:Int
    let webCount:Int
}
final class AXReader {
    var pid:pid_t=0
    var app:AXUIElement?
    var winRect=CGRect.zero
    var nodes=0, limited=false
    var main=[Bit](),rest=[Bit]()
    var until=Date()
    var roles=[String:Int]()
    var failures=0
    var manual:Int32=0,enhanced:Int32=0
    var lastEnable=Date.distantPast
    var emptyLast=true
    var visited=Set<AXUIElement>()
    var expanded=false
    func enable(_ app:AXUIElement){
        enhanced=AXUIElementSetAttributeValue(app,"AXEnhancedUserInterface" as CFString,kCFBooleanTrue).rawValue
        manual=AXUIElementSetAttributeValue(app,"AXManualAccessibility" as CFString,kCFBooleanTrue).rawValue
        lastEnable=Date()
    }
    func locateContent(_ app:AXUIElement,_ window:AXUIElement){
        var anchors=[AXUIElement]()
        if let focus=element(attr(app,"AXFocusedUIElement")) { anchors.append(focus) }
        for (dx,dy) in [(0.53,0.5),(0.42,0.27),(0.6,0.70),(0.58,0.4)]{
            var hit:AXUIElement?
            AXUIElementCopyElementAtPosition(app,Float(winRect.minX+dx*winRect.width),Float(winRect.minY+dy*winRect.height),&hit)
            if let x=hit {anchors.append(x)}
        }
        var explored=Set<AXUIElement>()
        for leaf in anchors{
            var chain=[AXUIElement](), current:AXUIElement?=leaf
            var exact=false
            for _ in 0..<95 {
                guard let e=current,!chain.contains(e) else{break}
                if CFEqual(e,window){exact=true;break}
                if (attr(e,"AXRole") as? String)=="AXWindow"{break}
                chain.append(e);current=element(attr(e,"AXParent"))
            }
            guard exact || element(attr(leaf,"AXWindow")).map({CFEqual($0,window)})==true else{continue}
            // Walk only unvisited descendants in the same window. Prefer a document root.
            let root=chain.first(where:{e in
                let role=attr(e,"AXRole") as? String
                return role=="AXWebArea" || role=="AXScrollArea"
            }).flatMap{visited.contains($0) ? nil:$0} ?? chain.reversed().first(where:{!visited.contains($0)}) ?? leaf
            guard explored.insert(root).inserted else{continue}
            walk(root,0,false,false)
            if main.count>4 || rest.count>12 {break}
        }
    }
    func children(_ obj:AnyObject?)->[AXUIElement] {
        if let list=obj as? [AnyObject]{return list.compactMap{element($0)}}
        if let single=element(obj){return [single]}
        return []
    }
    let names=["AXRole","AXSubrole","AXTitle","AXDescription","AXValue","AXChildren","AXIdentifier","AXDOMIdentifier","AXHelp"] as CFArray
    func read(_ p:pid_t,force:Bool=false)->Snapshot? {
        if pid != p || app == nil {
            pid=p;app=AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app!,1.2)
            lastEnable=Date.distantPast;emptyLast=true
        }
        guard let app=app,let w=getWindow(app),let frame=rect(w),frame.height>180,frame.width>240,(attr(w,"AXMinimized") as? Bool) != true else{return nil}
        if force || (emptyLast && Date().timeIntervalSince(lastEnable)>12) {
            enable(app)
            Thread.sleep(forTimeInterval:0.32)
        }
        winRect=frame;nodes=0;limited=false;main=[];rest=[];roles=[:];failures=0
        expanded=false;visited.removeAll()
        defer {visited.removeAll();main=[];rest=[]}
        until=Date().addingTimeInterval(8)
        let title=attr(w,"AXTitle") as? String ?? ""
        walk(w,0,false,false)
        func content(_ b:[Bit])->Int{b.filter{$0.kind == .text || $0.kind == .heading}.count}
        if !limited && (nodes<=20 || (content(main)==0 && content(rest)<4) || (force && content(main)==0)) {
            expanded=true;visited.removeAll();roles=[:];nodes=0;main=[];rest=[]
            walk(w,0,false,false)
            if !limited && (content(main)==0 || nodes<=20) {locateContent(app,w)}
        }
        let src=content(main)>0 ? main:rest
        let out=Outline(src)
        let web=roles["AXWebArea"] ?? 0
        emptyLast=out.entries.isEmpty || nodes<=20
        let summary=roles.keys.sorted().prefix(18).map{"\($0.replacingOccurrences(of:"AX",with:"")) \(roles[$0]!)"}.joined(separator:" · ")
        let stats="正文区 \(web) · 文字 \(content(src)) · 读取异常 \(failures)\n增强 \(enhanced) · 手动 \(manual) · \(expanded ? "扩展读取":"常规读取")\n"+summary
        return Snapshot(pid:pid,win:w,frame:frame,title:title,outline:out,limited:limited,nodes:nodes,stats:stats,textCount:content(src),webCount:web)
    }
    func walk(_ el:AXUIElement,_ depth:Int,_ inside:Bool,_ inHeading:Bool){
        if limited || depth>105{return}
        if nodes>18500 || Date()>until {limited=true;return}
        guard visited.insert(el).inserted else{return}
        nodes+=1
        var vals:CFArray?
        var a=[AnyObject]()
        if AXUIElementCopyMultipleAttributeValues(el,names,AXCopyMultipleAttributeOptions(rawValue:0),&vals) == .success,let batch=vals as? [AnyObject],batch.count==9 {a=batch}
        if a.isEmpty || !(a[0] is String) {
            failures+=1
            a=(names as! [String]).map{attr(el,$0) ?? NSNull()}
        }
        func str(_ i:Int)->String{
            if let rich=a[i] as? NSAttributedString{return rich.string}
            return a[i] as? String ?? ""
        }
        let role=str(0),sub=str(1)
        roles[role.isEmpty ? "unknown":role,default:0]+=1
        if ["AXMenu","AXMenuBar","AXTextField","AXSearchField","AXComboBox","AXScrollBar","AXSidebar","AXTabGroupButton","AXPopUpButton","AXSheet","AXDialog"].contains(role) || ["AXLandmarkNavigation","AXLandmarkSearch","AXSecureTextField"].contains(sub){return}
        if !expanded && (role=="AXToolbar" || ["AXLandmarkBanner","AXLandmarkContentInfo","AXLandmarkComplementary"].contains(sub)){return}
        let id=(str(6)+" "+str(7)).lowercased()
        if has(id,["sidebar","composer-input","prompt-textarea","chat-history-list","chat-input","search-dialog"]){return}
        let focused=inside || sub=="AXLandmarkMain" || role=="AXLandmarkMain" || has(id,["conversation-turn","chat-transcript","chat-messages"])
        func emit(_ b:Bit){
            if focused{main.append(b)}else{rest.append(b)}
        }
        let label=str(2).isEmpty ? str(3):str(2)
        var kids=children(a[5])
        if expanded && !["AXStaticText","AXHeading","AXLink","AXImage","AXButton","AXTextArea"].contains(role) {
            if kids.isEmpty {kids=children(attr(el,"AXChildren"))}
            if kids.isEmpty || ["AXWindow","AXGroup","AXWebArea","AXScrollArea","AXSplitGroup"].contains(role) {
                for key in ["AXContents","AXChildrenInNavigationOrder","AXVisibleChildren","AXRows"] {
                    if key=="AXRows" && !kids.isEmpty{continue}
                    let extra=children(attr(el,key))
                    if kids.isEmpty {kids=extra}
                    else if !extra.isEmpty && nodes<=45 {let known=Set(kids);kids+=extra.filter{!known.contains($0)}}
                }
            }
        }
        if role=="AXTextArea" {
            var writable=DarwinBoolean(false)
            guard AXUIElementIsAttributeSettable(el,"AXValue" as CFString,&writable) == .success,!writable.boolValue,
                  (attr(el,"AXEditable") as? Bool) != true else{return}
            if kids.isEmpty && str(4).count>4{emit(Bit(.text,String(str(4).prefix(24000)),el));return}
        }
        if role=="AXButton" || role=="AXToggle" || role=="AXCheckBox" || role=="AXRadioButton"{
            for t in [str(2),str(3),str(8),str(4)] {
                if let kind=marker(t,button:true){emit(Bit(kind));break}
            }
            return
        }
        if role=="AXHeading" || role=="AXStaticText" || role=="AXLink" || role=="AXGroup" || role=="AXArticle" || role=="AXGenericElement" {
            let s=clean(role=="AXStaticText" && !str(4).isEmpty ? str(4):label)
            if let k=marker(s,button:false){emit(Bit(k));if role=="AXStaticText" || role=="AXHeading"{return}}
            else if role=="AXStaticText" || role=="AXHeading" || role=="AXLink" {
                if !s.isEmpty {
                    if !expanded && !focused && !inside && s.count<90,let r=rect(el),r.maxX<winRect.minX+min(255,winRect.width*0.27){return}
                    if !["ChatGPT","ChatGPT can make mistakes. Check important info.","ChatGPT 也可能会犯错。请核查重要信息。","滚动到底部","Scroll to bottom"].contains(s) {
                        emit(Bit((role=="AXHeading" || inHeading) ? .heading:.text,String(s.prefix(24000)),el))
                    }
                    return
                }
            }
        }
        if kids.isEmpty && ["AXGroup","AXGenericElement","AXArticle","AXParagraph","AXSection","AXText","AXWebArea"].contains(role){
            let text=clean(str(4).isEmpty ? label:str(4))
            if text.count>=6 && marker(text,button:false)==nil && (focused || expanded || role=="AXParagraph"){
                emit(Bit(.text,String(text.prefix(24000)),el))
            }
        }
        let start=focused ? main.count:rest.count
        for c in kids {walk(c,depth+1,focused,inHeading || role=="AXHeading");if limited{break}}
        if role=="AXHeading" {
            func merge(_ b:inout [Bit]){
                if b.count>start && b[start...].allSatisfy({$0.kind == .heading}) {
                    let t=b[start...].map{$0.text}.joined(separator:" ")
                    b.removeSubrange(start...)
                    b.append(Bit(.heading,t,el))
                }
            }
            if focused{merge(&main)}else{merge(&rest)}
        }
    }
}
