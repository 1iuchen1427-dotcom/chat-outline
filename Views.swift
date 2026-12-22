import SwiftUI
let sea=Color(red:0.04,green:0.59,blue:0.52)
struct Tool:View {
    let icon:String,tip:String
    let act:()->Void
    init(_ icon:String,_ tip:String,_ act:@escaping ()->Void){self.icon=icon;self.tip=tip;self.act=act}
    var body:some View{
        Button(action:act){Image(systemName:icon).font(.system(size:13,weight:.medium)).frame(width:23,height:25).contentShape(Rectangle())}.buttonStyle(.plain).help(tip).accessibilityLabel(tip)
    }
}
struct DotRow:View {
    @ObservedObject var m:Model
    let row:Entry
    var over:Bool{m.hovered==row.key}
    var saved:Bool{m.stars.contains(row.key)}
    var active:Bool{m.selected==row.key}
    var body:some View{
        HStack(spacing:0){
            Button{m.pick(row)} label:{
                HStack(spacing:6){
                    ZStack{
                        Rectangle().fill(Color.secondary.opacity(0.21)).frame(width:1)
                        Circle().fill(saved ? Color.orange:(active || over ? sea:Color.secondary.opacity(row.part ? 0.5:0.9))).frame(width:row.part ? 6:9,height:row.part ? 6:9)
                        if active {Circle().stroke(sea,lineWidth:1.6).frame(width:16,height:16)}
                    }.frame(width:m.compact ? 31:20)
                    if !m.compact {
                        VStack(alignment:.leading,spacing:4){
                            if !row.part {
                                Text((m.ocr ? "识别行  ":(m.blocks ? "段落  ":"回答  "))+String(format:"%02d",row.group)).font(.system(size:11,weight:.semibold,design:.rounded)).foregroundStyle(sea)
                            }
                            Text(row.title).font(.system(size:row.part ? 12:13,weight:row.part ? .regular:.medium)).foregroundStyle(row.part ? Color.secondary:Color.primary).lineLimit(row.part ? 2:3).multilineTextAlignment(.leading).lineSpacing(2)
                        }.padding(.leading,row.part ? 7:0).padding(.vertical,row.part ? 6:10).frame(maxWidth:.infinity,alignment:.leading)
                    }
                }.frame(minHeight:m.compact ? 29:30).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("跳转到"+row.title)
            if !m.compact {
                Tool(saved ? "star.fill":"star",saved ? "取消星标":"在当前对话中标星"){m.bookmark(row)}
                    .foregroundColor(saved ? Color.orange:Color.secondary).opacity(saved || over ? 1:0.34)
            }
        }.padding(.horizontal,m.compact ? 0:4).background(RoundedRectangle(cornerRadius:8).fill(sea.opacity(active ? 0.16:(over ? 0.08:0))))
        .background(HoverSurface{v in m.hover(row,inside:v)})
        .contextMenu{
            Button("定位原文"){m.pick(row)}
            Button(saved ? "取消星标":"添加星标"){m.bookmark(row)}
            Button("复制原文短句"){m.copyQuote(row)}
        }
    }
}
struct Sidebar:View {
    @ObservedObject var m:Model
    var body:some View{
        VStack(spacing:0){
            if !m.trusted {permission}
            else if m.compact {mini}
            else {
                HStack(spacing:3){
                    Image(systemName:"point.3.connected.trianglepath.dotted").foregroundStyle(sea)
                    Text("对话导航").font(.system(size:14,weight:.semibold))
                    Spacer()
                    Tool("arrow.clockwise","重新读取当前窗口"){m.refresh()}
                    Tool("info.circle","使用说明和读取状态"){m.info.toggle();m.move?()}
                    Tool("sidebar.right","收起为时间轴"){m.toggle()}
                    Tool("xmark","退出对话导航"){NSApp.terminate(nil)}
                }.padding(.horizontal,12).padding(.vertical,10)
                Divider()
                if m.info {helpView}
                else if m.entries.isEmpty {empty}
                else {timeline}
                Divider()
                HStack(spacing:5){
                    Circle().fill(m.entries.isEmpty || m.limited ? Color.orange:sea).frame(width:6,height:6)
                    Text(m.note.isEmpty ? m.status:m.note).font(.system(size:11)).foregroundStyle(.secondary).lineLimit(2)
                    Spacer()
                    Tool(m.left ? "rectangle.righthalf.inset.filled":"rectangle.lefthalf.inset.filled","移至另一侧"){m.left.toggle();m.move?()}
                }.padding(.horizontal,12).padding(.vertical,4)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.secondary.opacity(0.18)))
        .tint(sea)
    }
    var permission:some View{
        VStack(alignment:.leading,spacing:14){
            HStack{Image(systemName:"point.3.connected.trianglepath.dotted").font(.system(size:26)).foregroundStyle(sea);Spacer();Tool("xmark","退出"){NSApp.terminate(nil)}}
            Text("对话导航").font(.title2.bold())
            Text("在 ChatGPT 旁边浏览回答和章节，点击圆点回到原文。").font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text("首次使用").font(.headline)
            Text("在「隐私与安全性 → 辅助功能」中允许「对话导航」，再回到 ChatGPT 的普通聊天窗口。若列表没有这项，点 ＋ 选中此应用。").fixedSize(horizontal:false,vertical:true)
            Text("只处理前台 ChatGPT 窗口。默认不截屏。可单独开启本机文字识别，图像不保存、不上传。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Button("打开辅助功能设置"){m.permission()}.buttonStyle(.borderedProminent).controlSize(.large)
        }.padding(22)
    }
    var helpView:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:13){
                Text("对话导航 1.2 · 读取状态").font(.headline)
                Text(m.debug).font(.system(size:11,design:.monospaced)).textSelection(.enabled)
                if m.snapshot != nil {screenControls}
                Divider()
                Text("目录按正文可见部分约 35% 处的章节自动高亮。将指针移入目录暂停自动滚动，移出后恢复。点准星开关跟随。")
                Text("收起后悬停圆点预览原文，点击跳转。回转箭头返回跳转前的位置。文字识别模式按每次识别的可见行更新。")
                Text("默认读取 ChatGPT 提供的文字。看不到旧内容时，向上滚动加载后刷新。无法区分回答时会显示段落。")
                Text("跳转失败时，右键条目复制短句，在聊天中按 ⌘F 查找。")
                Divider()
                Text("文字识别模式仅能索引看过的行，可能有错字。点击行时最多尝试滚动 10 次，切换到其他应用会停止识别。").font(.callout)
                Text("只在本机内存中处理。切换对话或退出后会清除星标。").font(.caption).foregroundStyle(.secondary)
                Button("返回目录"){m.info=false}
            }.frame(maxWidth:.infinity,alignment:.leading).padding(16)
        }
    }
    var screenControls:some View{
        VStack(spacing:8){
            if m.ocr {
                Button("停止文字识别"){m.disableOCR()}
            } else {
                Text("可选模式会用系统录屏权限读取前台 ChatGPT 窗口正文区域，只在本机识别，不保存图片。").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                Button(m.needsCapture ? "重新检查录屏权限":"开启本机文字识别"){m.enableOCR()}.buttonStyle(.borderedProminent)
                if m.needsCapture{
                    Button("打开录屏权限设置"){m.captureSettings()}
                    Text("允许后请退出并重开对话导航。").font(.caption)
                }
            }
        }.multilineTextAlignment(.center)
    }
    var empty:some View{
        ScrollView{
        VStack(spacing:12){
            Image(systemName:"text.bubble").font(.system(size:30)).foregroundStyle(sea)
            Text(m.ocr ? "本机文字识别":(m.detected ? "等待聊天内容":"请打开 ChatGPT")).font(.headline)
            Text(m.ocr ? (m.ocrBusy ? "正在识别画面，首次加载可能需要半分钟。":"请让聊天正文显示在窗口中央。"):(m.detected ? "请打开已有回答的聊天，点下方按钮重新连接正文区域。":"切回普通聊天窗口，导航会自动跟随。")).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            Button(m.ocr ? "刷新画面":"重新连接并读取"){m.refresh()}.disabled(m.ocrBusy)
            if m.snapshot != nil {Divider();screenControls}
        }.frame(maxWidth:.infinity).padding(16)
        }
    }
    var followControl:some View{
        Tool(m.follow ? "scope":"pause.circle",m.follow ? "暂停阅读跟随":"恢复阅读跟随"){m.changeFollow()}
            .foregroundStyle(m.follow ? sea:Color.secondary)
    }
    var mini:some View{
        VStack(spacing:3){
            Tool("sidebar.right","展开对话导航"){m.toggle()}.padding(.top,7)
            if m.entries.isEmpty{Spacer();Image(systemName:"ellipsis").foregroundStyle(.secondary);Spacer()}
            else {rows}
            followControl
            if m.previous != nil {goBack}
            Tool("arrow.clockwise","刷新"){m.refresh()}.padding(.bottom,7)
        }
    }
    var goBack:some View{
        Tool("arrow.uturn.backward","回到上一次定位"){
            if let e=m.entries.first(where:{$0.key==m.previous}){m.pick(e)}
        }.disabled(m.previous==nil)
    }
    func followRow(_ proxy:ScrollViewProxy) {
        guard let k=m.selected,!m.pointerInList,
              (m.compact ? m.entries:m.matching).contains(where:{$0.key==k}) else{return}
        proxy.scrollTo(k,anchor:.center)
    }
    var rows:some View{
        ScrollViewReader{proxy in
            ScrollView(.vertical,showsIndicators:!m.compact){
                LazyVStack(spacing:0){ForEach(m.compact ? m.entries:m.matching){row in
                    DotRow(m:m,row:row).id(row.key)
                }}.padding(.horizontal,m.compact ? 0:8)
            }.background(HoverSurface{inside in m.listHover(inside)})
            .onChange(of:m.scrollRequest){_,_ in followRow(proxy)}
            .onChange(of:m.onlyStars){_,_ in followRow(proxy)}
            .onChange(of:m.filter){_,text in if text.isEmpty{followRow(proxy)}}
            .onAppear{followRow(proxy)}
            .onDisappear{m.listHover(false)}
        }
    }
    var timeline:some View{
        VStack(spacing:0){
            HStack(spacing:6){
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索标题和摘要",text:$m.filter).textFieldStyle(.plain)
                if !m.filter.isEmpty{Tool("xmark.circle.fill","清除"){m.filter=""}}
            }.padding(.horizontal,10).frame(height:32).background(RoundedRectangle(cornerRadius:8).fill(Color.secondary.opacity(0.09))).padding(.horizontal,13).padding(.top,12)
            HStack(spacing:5){
                Text(m.ocr ? "已读 \(m.entries.count) 行" : "\(m.entries.filter{!$0.part}.count) "+(m.blocks ? "段文字":"条回答")+"  ·  \(m.entries.filter{$0.part}.count) 小节").font(.caption).foregroundStyle(.secondary)
                Spacer()
                followControl
                goBack
                Tool(m.onlyStars ? "star.fill":"star","仅看星标"){m.onlyStars.toggle()}.foregroundStyle(m.onlyStars ? Color.orange:Color.secondary)
            }.padding(.horizontal,14).padding(.vertical,5)
            if m.ocr{
                HStack{
                    Button("向上扫描 5 屏"){if let s=m.snapshot {m.scanPage(s,more:true)}}.disabled(m.ocrBusy)
                    Button("停止识别"){m.disableOCR()}
                }.padding(.bottom,6)
            }
            if m.matching.isEmpty{Spacer();Text(m.onlyStars ? "未找到星标条目":"没有匹配内容").foregroundStyle(.secondary);Spacer()}
            else{rows}
            if m.preview != nil{
                Divider()
                Text(m.preview ?? "").font(.system(size:12)).lineSpacing(2).lineLimit(4).frame(maxWidth:.infinity,alignment:.topLeading).frame(height:68,alignment:.topLeading).padding(11).background(sea.opacity(0.06)).allowsHitTesting(false)
            }
        }
    }
}
