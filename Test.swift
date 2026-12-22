import ApplicationServices
import Foundation
@main struct Test {
 static func main(){
  let a=Outline([Bit(.user),Bit(.text,"问题一"),Bit(.copy),Bit(.assistant),Bit(.text,"简介"),Bit(.heading,"第一章"),Bit(.text,"正文"),Bit(.heading,"第二章"),Bit(.text,"第二节"),Bit(.copy),Bit(.rating),Bit(.user),Bit(.text,"追问"),Bit(.assistant),Bit(.text,"答疑")])
  precondition(a.entries.map{$0.title} == ["简介","第一章","第二章","答疑"])
  precondition(a.entries.map{$0.group} == [1,1,1,2] && !a.isBlocks)
  let b=Outline([Bit(.text,"question1"),Bit(.copy),Bit(.edit),Bit(.heading,"Explanation"),Bit(.text,"Body"),Bit(.copy),Bit(.rating),Bit(.rating),Bit(.text,"question2"),Bit(.copy),Bit(.text,"next answer"),Bit(.copy),Bit(.rating)])
  precondition(b.entries.map{$0.title} == ["Explanation","next answer"])
  let c=Outline([Bit(.text,"A"),Bit(.heading,"B"),Bit(.text,"blah"),Bit(.heading,"C")])
  precondition(c.isBlocks && c.entries.count==3)
  let dup=Outline([Bit(.assistant),Bit(.text,"a"),Bit(.assistant),Bit(.text,"a")])
  precondition(Set(dup.entries.map{$0.key}).count==2)
  precondition(marker("Copy code",button:true)==nil && marker("ChatGPT 说：",button:false) == .assistant)
  precondition(marker("Good response",button:true) == .rating && marker("复制",button:true) == .copy)
  let box=CGRect(x:10,y:100,width:600,height:450)
  precondition(distance(-300,within:box)<0 && distance(600,within:box)>0 && distance(150,within:box)==0)
  let unpaired=Outline([Bit(.text,"正常正文不能丢失"),Bit(.copy),Bit(.assistant)])
  precondition(unpaired.isBlocks && unpaired.entries.map{$0.title} == ["正常正文不能丢失"])
  let labels=Outline([Bit(.user),Bit(.text,"部分可读的对话"),Bit(.copy)])
  precondition(labels.entries.count==1 && labels.isBlocks)
  let reader=AXReader()
  let fakeElement=AXUIElementCreateApplication(getpid())
  precondition(reader.children([fakeElement] as NSArray).count==1 && reader.children(fakeElement).count==1 && reader.children(NSNull()).isEmpty)
  let viewport=CGRect(x:0,y:0,width:700,height:1000)
  func locate(_ offset:CGFloat,_ old:String?=nil,_ pin:ReadingPoint?=nil)->String?{
    Reading.locate(400,in:viewport,previous:old,pinned:pin){ i in
        ReadingPoint(key:String(i),y:CGFloat(i)*200-offset)
    }?.key
  }
  precondition(locate(0)=="1" && locate(340)=="3" && locate(0,"3")=="1")
  precondition(locate(50,"1")=="1" && locate(59,"1")=="2" && locate(48,"2")=="2")
  precondition(locate(60000)=="301")
  precondition(locate(0,nil,ReadingPoint(key:"4",y:800))=="4")
  precondition(locate(95,nil,ReadingPoint(key:"4",y:800))=="2")
  let partial=Reading.locate(4,in:viewport,previous:nil,pinned:nil){i in
    i==1 ? nil:ReadingPoint(key:String(i),y:CGFloat(i)*120)
  }
  precondition(partial?.key=="2")
  precondition(Reading.locate(0,in:viewport,previous:nil,pinned:nil){_ in nil}==nil)
  for screen in [CGRect(x:-1440,y:-180,width:1440,height:900),CGRect(x:0,y:25,width:1200,height:775)]{
    for x in [screen.minX,screen.maxX-38] {
      for y in [screen.minY,screen.midY,screen.maxY]{
        let rail=CGRect(x:x,y:screen.minY,width:38,height:screen.height)
        let card=Reading.popupFrame(panel:rail,mouse:CGPoint(x:x,y:y),area:screen,size:CGSize(width:300,height:178))
        precondition(screen.contains(card) && !rail.intersects(card))
      }
    }
  }
  print("PASS: forward, reverse, stable boundary, sparse entries, long thread, pin after clicking, preview edges on both screens")
  print("PASS: markers, headers, user exclusions, English/Chinese actions, duplicates, fallback sections, viewport direction")
 }
}
