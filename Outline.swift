import Foundation
import ApplicationServices

func clean(_ s:String)->String { s.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ") }
func has(_ s:String,_ parts:[String])->Bool { parts.contains(where:{s.contains($0)}) }
let bundleIDs:Set<String> = ["com.openai.codex","com.openai.chat"]
enum Kind {case text,heading,assistant,user,copy,rating,edit}
struct Bit {
    let kind:Kind
    let text:String
    let ref:AXUIElement?
    init(_ kind:Kind,_ text:String="",_ ref:AXUIElement?=nil){self.kind=kind;self.text=clean(text);self.ref=ref}
}
struct Entry:Identifiable {
    let id:Int
    let group:Int
    let part:Bool
    let title:String
    let preview:String
    let key:String
    let targets:[Bit]
}
func marker(_ raw:String,button:Bool)->Kind? {
    let s=clean(raw.lowercased()).trimmingCharacters(in:CharacterSet(charactersIn:"：: "))
    if button {
        if has(s,["copy code","复制代码","copy link","复制链接","copy equation","复制公式","copy table","复制表格"]) {return nil}
        if has(s,["good response","bad response","good answer","bad answer","thumbs up","thumbs down","read aloud","regenerate","rate response","helpful response","like response","dislike response","大声朗读","重新生成","赞同回答","不好的回答","好的回答","不错的回复","不佳的回复","好回答","差评","赞此回复","踩此回复","满意的回答","不喜欢此回答","赞同此回答","回复不错","回复不佳","朗读","很好的回答"]) || ["赞","踩","有帮助","没帮助","点赞","点踩"].contains(s){return .rating}
        if ["edit message","edit prompt","编辑消息","编辑提示","编辑问题"].contains(s){return .edit}
        if ["copy","复制","拷贝","复制回复","复制消息","复制回答","copy response","copy message","copy text","复制文本"].contains(s){return .copy}
        return nil
    }
    if ["chatgpt said","chatgpt says","chatgpt 说","chatgpt 说过","chatgpt 说道","chatgpt 说了","chatgpt 說","chatgpt 说过的话","chatgpt 说过以下内容","chatgpt 说过以下内容：","assistant said","chatgpt said that","chatgpt说","chatgpt 的回答","chatgpt 回复","chatgpt 的回复","chatgpt 回答"].contains(s){return .assistant}
    if ["you said","you","you asked","你说","你说过","你说过的话","你說","您说","您说过","你的问题","你的消息"].contains(s){return .user}
    return nil
}
struct Outline {
    var entries:[Entry]=[]
    var isBlocks=false
    init(_ bits:[Bit]){
        let explicit=bits.contains{$0.kind == .assistant}
        let rated=bits.contains{$0.kind == .rating}
        let hasCopy=bits.contains{$0.kind == .copy}
        var groups=[[Bit]](), buf=[Bit](), author:Kind?=nil
        var acts=Set<Kind>()
        func flush(_ terminal:Bool=false){
            defer {buf=[];acts=[]}
            guard !buf.isEmpty else{return}
            if author == .user || acts.contains(.edit) {return}
            if explicit && author != .assistant && !acts.contains(.rating){return}
            if !explicit && rated && !acts.contains(.rating) && author != .assistant && !(terminal && buf.contains(where:{$0.kind == .heading})) {return}
            groups.append(buf)
        }
        for b in bits {
            switch b.kind {
            case .assistant,.user:
                flush();author=b.kind
            case .copy,.rating,.edit:
                if !buf.isEmpty {acts.insert(b.kind)}
            case .heading,.text:
                if !acts.isEmpty {flush();author=nil}
                if !b.text.isEmpty {buf.append(b)}
            }
        }
        flush(true)
        isBlocks = !(explicit || rated) || groups.isEmpty
        if groups.isEmpty {
            groups=[bits.filter{$0.kind == .heading || $0.kind == .text}]
        }
        if isBlocks && (!hasCopy || groups.count==1) {
            var split=[[Bit]]()
            for g in groups {
                var a=[Bit](), chars=0
                for b in g {
                    if !a.isEmpty && (b.kind == .heading || chars>360) { split.append(a); a=[];chars=0 }
                    a.append(b);chars += b.text.count
                }
                if !a.isEmpty{split.append(a)}
            }
            groups=split
        }
        var occurrence=[String:Int]()
        for (index,g) in groups.enumerated() where !g.isEmpty {
            var starts=[0]
            for j in g.indices.dropFirst() where g[j].kind == .heading {starts.append(j)}
            for (n,start) in starts.enumerated() {
                let end=n+1<starts.count ? starts[n+1]:g.count
                let section=Array(g[start..<end])
                let full=section.map{$0.text}.joined(separator:" ")
                let first=section[0].text
                let heading=section[0].kind == .heading
                let title=String((heading ? first:full).prefix(76))
                let base=String(g[0].text.prefix(70))+"|"+String(full.prefix(92))
                occurrence[base,default:0]+=1
                entries.append(Entry(id:entries.count,group:index+1,part:n>0,title:title,preview:String(full.prefix(480)),key:base+"|"+String(occurrence[base]!),targets:Array(section.prefix(5))))
            }
        }
    }
}
