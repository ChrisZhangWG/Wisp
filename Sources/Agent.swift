import PDFKit
import SwiftUI

private typealias JSON = [String:Any]
private func encoded(_ value:Any) -> String {
    guard let data=try? JSONSerialization.data(withJSONObject:value,options:[.sortedKeys,.withoutEscapingSlashes]) else{return "{}"}
    return String(decoding:data,as:UTF8.self)
}

struct Suggestion:Codable,Equatable {
    let action:String, page:Int, quote:String, color:Tint, note:String
    func locate(_ doc:PDFDocument)throws -> Passage {
        guard ["underline","highlight","add_text"].contains(action),page>0,page<=doc.pageCount,
              let text=doc.page(at:page-1)?.string, quote.utf16.count<=4096,note.count<=500,
              action != "add_text" || !note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              let part=verify(Quote(page:page,quote:quote),[Source(page:page-1,text:text)],doc) else {
            throw Problem("Use a unique quote of at least six characters on the specified page. Text notes require a note.")
        }
        return part
    }
    var summary:String {"p. \(page) · \(action) · \(color.rawValue)\n“\(quote)”\n\(note)"}
}
private struct Queue {
    let url:URL
    init(_ file:URL){url=file.deletingPathExtension().appendingPathExtension("review")}
    func locked<T>(_ body:() throws -> T)throws -> T {
        let fd=open(url.path+".lock",O_CREAT | O_RDWR,0o600)
        guard fd>=0 else{throw Problem("Cannot open review lock.")}
        defer{close(fd)}
        guard flock(fd,LOCK_EX | LOCK_NB)==0 else{throw Problem("Markup is being updated. Try again.")}
        return try body()
    }
    func read()throws -> [Suggestion] {
        if !FileManager.default.fileExists(atPath:url.path){return []}
        let items=try JSONDecoder().decode([Suggestion].self,from:Data(contentsOf:url))
        guard items.count<=50 else{throw Problem("Review up to 50 marks at once.")}
        return items
    }
    func write(_ items:[Suggestion])throws {
        try JSONEncoder().encode(items).write(to:url,options:.atomic)
    }
}
struct AgentReview:View {
    @ObservedObject var b:Book
    @ObservedObject var type=Typography.shared
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(b.proposals.isEmpty ? "No pending changes":"Check each quote before applying.").foregroundStyle(.secondary)
                Spacer()
                tool("arrow.clockwise","Reload"){b.reviewAgent()}
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:14) {
                    ForEach(b.proposals.indices,id:\.self){i in
                        let item=b.proposals[i]
                        VStack(alignment:.leading,spacing:8){
                            HStack{
                                Image(systemName:item.action=="add_text" ? "textbox":(item.action=="underline" ? "underline":"highlighter"))
                                Text(item.action=="add_text" ? "Add Text":item.action.capitalized).font(type.ui(15,true))
                                if item.action != "add_text" {Circle().fill(Color(nsColor:item.color.color)).frame(width:9,height:9)}
                                Spacer()
                                tool("xmark","Discard suggestion"){b.resolveAgent(removing:i)}
                            }
                            if let part=try? item.locate(b.doc){Reference(b:b,a:part)}
                            else{Text("Quote no longer matches. Discard this suggestion.").foregroundStyle(.orange)}
                            if !item.note.isEmpty{Text(item.note).fixedSize(horizontal:false,vertical:true)}
                            Divider()
                        }
                    }
                }
            }
            Text("Saved on this Mac. The PDF stays unchanged.").font(type.ui(12)).foregroundStyle(.secondary)
            Button("Apply All (\(b.proposals.count))"){b.resolveAgent()}.buttonStyle(.borderedProminent).tint(jade).controlSize(.large).disabled(b.proposals.isEmpty)
        }
    }
}
extension Book {
    func reviewAgent(){
        window?.makeFirstResponder(pdf);openPanel(.review)
        do{proposals=try Queue(file).read()}catch{proposals=[];status=error.localizedDescription}
    }
    func resolveAgent(removing index:Int?=nil){
        let queue=Queue(file)
        do{
            try queue.locked {
                guard try queue.read()==proposals else{throw Problem("Changes arrived. Reload and review them first.")}
                if let index {
                    var next=proposals;next.remove(at:index);try queue.write(next);proposals=next
                }else if !proposals.isEmpty {
                    let located=try proposals.map{try $0.locate(doc)}
                    try applyAgent(proposals,located)
                    try queue.write([]);proposals=[];pdf.highlightedSelections=[]
                    status="Applied locally. Press ⌘Z to undo."
                }
            }
        }catch{status=error.localizedDescription}
    }
    fileprivate func applyAgent(_ items:[Suggestion],_ located:[Passage])throws {
        var next=record
        for (item,part) in zip(items,located){
            if item.action=="add_text" {
                guard let p=doc.page(at:part.page),let line=part.select(doc)?.selectionsByLine().last else{throw Problem("Missing text anchor.")}
                let r=line.bounds(for:p)
                var updated=next.boxes ?? []
                updated.append(PageText(page:part.page,point:CGPoint(x:r.minX,y:r.minY-2),text:item.note))
                next.boxes=updated
            }else{
                next.marks.insert(Mark(parts:[part],note:item.note,tint:item.color,underline:item.action=="underline"),at:0)
            }
        }
        try JSONEncoder().encode(next).write(to:file,options:.atomic)
        checkpointMarkup();record=next
        for m in next.marks where rendered[m.id]==nil{paint(m)}
        layoutText()
    }
}

// The process owns one PDF. Tool arguments cannot select a different path.
final class AgentSession {
    private let doc:PDFDocument, file:URL, title:String
    private var queue:Queue {Queue(file)}
    private init(_ url:URL)throws{
        guard url.isFileURL,url.pathExtension.lowercased()=="pdf",let d=PDFDocument(url:url),!d.isLocked,d.pageCount>0 else{throw Problem("Expected one unlocked PDF.")}
        doc=d;title=url.lastPathComponent
        let dir=testing.map{URL(fileURLWithPath:$0)} ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Folio/Books")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        file=dir.appendingPathComponent(digest(url.standardizedFileURL.path)+".json")
    }
    private static let tools:[JSON]={
        let fields:JSON=["page":["type":"integer","minimum":1],"quote":["type":"string","description":"Unique page text, at least six non-space characters"],"query":["type":"string"],"note":["type":"string","maxLength":500],"color":["type":"string","enum":Tint.allCases.map(\.rawValue)]]
        func tool(_ name:String,_ desc:String,_ required:[String]=[],_ optional:[String]=[])->JSON{
            ["name":name,"description":desc,"inputSchema":["type":"object","properties":fields.filter{(required+optional).contains($0.key)},"required":required,"additionalProperties":false] as JSON]
        }
        return [tool("get_document","Name and page count of the authorized PDF"),
                tool("get_page","Extract a page's text, numbered from 1",["page"]),
                tool("search","Find up to 50 matching pages with excerpts",["query"]),
                tool("verify_quote","Check whether a quote matches exactly one passage",["page","quote"]),
                tool("get_annotations","Read saved local Folio annotations for this PDF"),
                tool("highlight","Propose a highlight for user review",["page","quote"],["color","note"]),
                tool("underline","Propose an underline for user review",["page","quote"],["color","note"]),
                tool("add_text","Propose a text box below a quotation for review",["page","quote","note"]),
                tool("list_pending","Review proposed markup"),
                tool("undo_pending","Withdraw the most recent pending suggestion")]
    }()
    private func execute(_ name:String,_ args:JSON)throws -> JSON{
        guard let schema=Self.tools.first(where:{$0["name"] as? String==name})?["inputSchema"] as? JSON,
              let properties=schema["properties"] as? JSON,let required=schema["required"] as? [String],
              required.allSatisfy({args[$0] != nil}),args.allSatisfy({key,v in
                  properties[key] != nil && (key=="page" ? v is Int && CFGetTypeID(v as CFTypeRef) != CFBooleanGetTypeID() : v is String)
              }) else{throw Problem("Unknown tool or invalid parameters. See tools/list.")}
        let n=args["page"] as? Int ?? 1
        guard n>0,n<=doc.pageCount else{throw Problem("Page outside document.")}
        switch name{
        case "get_document":return ["name":title,"pages":doc.pageCount]
        case "get_page":
            guard let t=doc.page(at:n-1)?.string,!t.isEmpty else{throw Problem("No extractable text.")}
            return ["page":n,"text":t]
        case "search":
            guard let q=args["query"] as? String,!q.isEmpty else{throw Problem("Enter a query.")}
            var hits=[JSON]()
            for i in 0..<doc.pageCount {
                autoreleasepool{
                    guard let t=doc.page(at:i)?.string,let r=t.range(of:q,options:.caseInsensitive) else{return}
                    hits.append(["page":i+1,"excerpt":String(t[..<r.lowerBound].suffix(70))+String(t[r])+String(t[r.upperBound...].prefix(100))])
                }
                if hits.count==50{break}
            }
            return ["pages":hits]
        case "get_annotations":
            let data=FileManager.default.fileExists(atPath:file.path) ? try Data(contentsOf:file):Data(#"{"marks":[]}"#.utf8)
            let obj=try JSONSerialization.jsonObject(with:data) as? JSON
            return ["marks":obj?["marks"] ?? [],"boxes":obj?["boxes"] ?? [],"pageIndexBase":0]
        case "list_pending":return ["pending":try queue.read().map(\.summary)]
        case "undo_pending":
            return try queue.locked {
            var items=try queue.read()
            guard !items.isEmpty else{throw Problem("Nothing pending.")}
            items.removeLast();try queue.write(items);return ["pending":items.count]
            }
        default:
            guard let tint=Tint(rawValue:args["color"] as? String ?? "yellow") else{throw Problem("Unknown color.")}
            let item=Suggestion(action:name,page:n,quote:args["quote"] as? String ?? "",color:tint,note:args["note"] as? String ?? "")
            if name=="verify_quote" {
                let part=try Suggestion(action:"highlight",page:n,quote:item.quote,color:tint,note:"").locate(doc)
                return ["page":n,"quote":part.text,"utf16Offset":part.range.location]
            }
            let part=try item.locate(doc)
            return try queue.locked {
            var items=try queue.read()
            if !items.contains(item){
                guard items.count<50 else{throw Problem("Review pending marks first.")}
                items.append(item);try queue.write(items)
            }
            return ["pending":items.count,"quote":part.text,"next":"Markup → Review Agent Markup… in Folio"]
            }
        }
    }
    private func respond(_ line:String){
        guard let req=(try? JSONSerialization.jsonObject(with:Data(line.utf8))) as? JSON else{
            print(encoded(["jsonrpc":"2.0","id":NSNull(),"error":["code":-32700,"message":"Parse error"] as JSON]));return
        }
        guard let id=req["id"] else{return}
        var out:JSON=["jsonrpc":"2.0","id":id]
        let params=req["params"] as? JSON ?? [:]
        switch req["method"] as? String{
        case "initialize":
            let version=params["protocolVersion"] as? String ?? ""
            out["result"]=["protocolVersion":["2024-11-05","2025-03-26","2025-06-18","2025-11-25"].contains(version) ? version:"2025-06-18","capabilities":["tools":JSON()],"serverInfo":["name":"folio","version":"0.4.0"]] as JSON
        case "ping":out["result"]=JSON()
        case "tools/list":out["result"]=["tools":Self.tools]
        case "tools/call":
            do{
                let result=try execute(params["name"] as? String ?? "",params["arguments"] as? JSON ?? [:])
                out["result"]=["content":[["type":"text","text":encoded(result)]]]
            }catch{out["result"]=["isError":true,"content":[["type":"text","text":error.localizedDescription]]] as JSON}
        default:out["error"]=["code":-32601,"message":"Method not found"] as JSON
        }
        print(encoded(out))
    }
    static func run(_ mode:String)->Never{
        do {
            let args=CommandLine.arguments
            if mode=="--help"{print("Folio --cli FILE.pdf TOOL [JSON] | --mcp FILE.pdf\n"+encoded(tools));exit(0)}
            guard mode=="--mcp" ? args.count==3 : (4...5).contains(args.count) else{throw Problem("See --help for usage.")}
            let session=try AgentSession(URL(fileURLWithPath:args[2]))
            if mode=="--mcp" {
                while let line=readLine(){autoreleasepool{session.respond(line);fflush(stdout)}}
            }else{
                guard let input=try JSONSerialization.jsonObject(with:Data((args.count==5 ? args[4]:"{}").utf8)) as? JSON else{throw Problem("Expected a JSON object.")}
                print(encoded(try session.execute(args[3],input)))
            }
            exit(0)
        } catch {FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8));exit(1)}
    }
}
