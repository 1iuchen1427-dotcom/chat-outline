import ApplicationServices
import SwiftUI
@main struct Preview {
 @MainActor static func main(){
    let _=NSApplication.shared
    let model=Model()
    model.trusted=true;model.detected=true
    model.entries=Outline([
        Bit(.assistant),Bit(.text,"如何直观理解反向传播？"),Bit(.heading,"从预测误差开始"),Bit(.text,"示例"),Bit(.heading,"链式法则的作用"),Bit(.text,"两个变化率为什么相乘？先看一段很短的时间：速度决定位置改变了多少，时间的长短又决定这段变化能持续多久。"),Bit(.rating),
        Bit(.assistant),Bit(.text,"为什么每一层都要保留输入？"),Bit(.heading,"用一个两层网络算一遍"),Bit(.heading,"哪些数据可以丢弃？"),Bit(.rating),
        Bit(.assistant),Bit(.heading,"梯度下降与学习率"),Bit(.text,"示例"),Bit(.heading,"步长过大会怎样"),Bit(.heading,"如何选择初始值"),Bit(.rating)
    ]).entries
    model.selected=model.entries[2].key
    model.stars.insert(model.entries[4].key)
    model.status="仅索引窗口已加载的文字"
    func render(_ w:Int,_ h:Int,_ name:String){
        let v=NSHostingView(rootView:Sidebar(m:model))
        v.sizingOptions=[]
        v.frame=NSRect(x:0,y:0,width:w,height:h)
        v.layoutSubtreeIfNeeded()
        let bit=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds,to:bit)
        try! bit.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name+".png"))
    }
    render(280,580,"sidebar")
    model.compact=true
    let sample=model.entries[2]
    var hoverCalls=[String]()
    model.popup={hoverCalls.append($0?.key ?? "closed")}
    let count=model.scrollRequest
    model.listHover(true)
    model.hover(sample,inside:true)
    precondition(hoverCalls.last==sample.key && model.hovered==sample.key)
    model.indicate(ReadingPoint(key:model.entries[4].key,y:20))
    precondition(model.selected==model.entries[4].key && model.scrollRequest==count)
    render(38,448,"dots")
    let card=NSHostingView(rootView:HoverCard(row:sample,mode:"回答",current:false,starred:false))
    let size=card.fittingSize
    precondition(size.width==300 && size.height>60 && size.height<250)
    card.sizingOptions=[]
    card.frame=NSRect(origin:.zero,size:size)
    card.layoutSubtreeIfNeeded()
    let b=card.bitmapImageRepForCachingDisplay(in:card.bounds)!
    card.cacheDisplay(in:card.bounds,to:b)
    try! b.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"card.png"))
    model.hover(sample,inside:false);model.listHover(false)
    precondition(hoverCalls.last=="closed" && model.hovered==nil && model.scrollRequest==count+1)
    model.changeFollow();model.indicate(ReadingPoint(key:sample.key,y:20))
    precondition(model.selected==model.entries[4].key)
    model.changeFollow();model.indicate(ReadingPoint(key:sample.key,y:20))
    precondition(model.selected==sample.key)
    print("PASS: custom compact hover card, leave, deferred centering, pause and resume")
    model.compact=false
    model.entries=[]
    let mock=AXUIElementCreateApplication(getpid())
    model.snapshot=Snapshot(pid:getpid(),win:mock,frame:.zero,title:"",outline:Outline([]),limited:false,nodes:10,stats:"",textCount:0,webCount:0)
    model.status="只读到窗口外层，可用文字识别"
    render(280,580,"empty")
    model.trusted=false
    render(350,454,"auth")
 }
}
