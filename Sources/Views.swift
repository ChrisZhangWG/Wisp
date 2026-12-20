import SwiftUI
import PDFKit

struct CanvasView:NSViewRepresentable {
    let b:Book
    func makeNSView(context:Context)->PDFView{b.pdf}
    func updateNSView(_ nsView:PDFView,context:Context){}
    func sizeThatFits(_ proposal:ProposedViewSize,nsView:PDFView,context:Context)->CGSize?{proposal.replacingUnspecifiedDimensions()}
}
func tool(_ icon:String,_ name:String,_ action:@escaping ()->Void)->some View{
    Button(action:action){Image(systemName:icon).frame(width:25,height:25).contentShape(Rectangle())}.buttonStyle(.plain).help(name)
}
struct Reference:View {
    @ObservedObject var type=Typography.shared
    let b:Book,a:Passage
    @State var hover=false
    var body:some View{
        Button{b.reveal([a])}label:{
            VStack(alignment:.leading,spacing:6){
                HStack{Text(a.ref).font(type.ui(12,true));Spacer();Image(systemName:"arrow.up.left")}.foregroundStyle(jade)
                Text(clean(a.text)).font(type.ui(15)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                if hover,let p=b.doc.page(at:a.page),let s=a.select(b.doc){
                    Image(nsImage:preview(p,s)).resizable().scaledToFit().allowsHitTesting(false)
                }
            }.padding(12).background(jade.opacity(hover ? 0.115:0.055),in:RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain).onHover{hover=$0}.contextMenu{Button("Copy Citation with Page Number"){clipboard(b.citation([a]))}}
    }
    func preview(_ page:PDFPage,_ s:PDFSelection)->NSImage{
        let box=page.bounds(for:.cropBox),r=s.bounds(for:page)
        let crop=CGRect(x:r.midX-175,y:r.midY-62,width:350,height:124).intersection(box)
        return NSImage(size:crop.size,flipped:false){_ in
            guard let ctx=NSGraphicsContext.current?.cgContext else{return false}
            ctx.setFillColor(NSColor.white.cgColor);ctx.fill(CGRect(origin:.zero,size:crop.size))
            ctx.translateBy(x:-crop.minX,y:-crop.minY)
            page.draw(with:.cropBox,to:ctx)
            ctx.setFillColor(NSColor.systemOrange.withAlphaComponent(0.32).cgColor)
            for l in s.selectionsByLine(){ctx.fill(l.bounds(for:page))}
            return true
        }
    }
}
struct Inspector:View {
    @ObservedObject var type=Typography.shared
    @ObservedObject var b:Book
    let panel:Panel
    @FocusState var active:Bool
    @State var key=""
    var title:String{
        switch panel{case .review:return "Agent Markup";case .ask:return "Chat";case .outline:return "Contents";case .notes:return "Notes";case .search:return "Find";case .settings:return "DeepSeek"}
    }
    var body:some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text(title).font(type.ui(18,true))
                Spacer()
                if panel == .ask{
                    tool("square.and.pencil","New Chat"){b.resetChat()}.disabled(b.busy)
                    tool("textformat","Fonts  ⌘,"){app.fonts()}
                    tool("gearshape","Settings"){b.openPanel(.settings)}
                }
                tool("xmark","Close"){b.panel=nil;b.fitAfterLayout();b.window?.makeFirstResponder(b.pdf)}
            }
            if !b.status.isEmpty{Text(b.status).font(type.ui(12)).foregroundStyle(.secondary)}
            switch panel{
            case .ask:ChatView(b:b)
            case .settings:settings
            case .review:AgentReview(b:b)
            case .notes:notes
            case .outline:contents
            case .search:search
            }
            Spacer(minLength:0)
        }.padding(17).onChange(of:panel){active=true}.onAppear{active=true}
    }
    @ViewBuilder var focus:some View{
        if let a=b.focus.first{
            HStack(alignment:.top){
                Text(a.ref).font(type.ui(12)).foregroundStyle(jade)
                Text(clean(b.focus.map(\.text).joined(separator:" "))).lineLimit(3).help(b.focus.map(\.text).joined(separator:"\n"))
                tool("xmark.circle","Clear Selection"){b.focus=[];b.pdf.clearSelection()}
            }.font(type.ui(13)).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder var settings:some View{
        Button("Reading Fonts…"){app.fonts()}
        Text("Connect your own DeepSeek account. Your key stays in macOS Keychain.").foregroundStyle(.secondary)
        TextField("Model ID",text:$b.model)
        SecureField("API Key",text:$key)
        Button("Save to Keychain"){
            let code=Vault.save(key.trimmingCharacters(in:.whitespacesAndNewlines));key="";b.status=code==0 ? "Key saved in Keychain":"Keychain error \(code)"
        }.disabled(key.isEmpty)
        Button("Remove Saved Key"){let result=Vault.save("");b.status="Keychain status \(result)"}
        Text("Requests may incur charges. Only the reviewed text and model settings are sent. Turn off history in the chat menu to send a standalone question.").foregroundStyle(.secondary)
        Button("Back to Chat"){b.openPanel(.ask)}
    }
    @ViewBuilder var notes:some View{
        Button("Review Agent Markup…"){b.reviewAgent()}
        focus
        TextField("Write a note about your selection…",text:$b.note,axis:.vertical).lineLimit(2...6).focused($active)
        HStack{Button("Save Note"){b.mark(b.focus,b.note)}.disabled(b.focus.isEmpty)
            Button("Copy Markdown"){clipboard(b.boxes.map{"p. \($0.page+1) · "+$0.text+"\n\n"}.joined()+b.record.marks.map{b.citation($0.parts)+"\n\n"+$0.note}.joined(separator:"\n\n---\n\n"))}}
        Text("Saved locally. Your PDF stays unchanged.").font(type.ui(12)).foregroundStyle(.secondary)
        ScrollView{LazyVStack(alignment:.leading,spacing:10){
            ForEach(b.boxes){item in
                HStack{
                    Button("Page \(item.page+1)"){b.showText(item)}
                    Spacer()
                    tool("trash","Delete Text"){b.deleteText(item.id)}
                }
                Text(item.text).textSelection(.enabled)
                Divider()
            }
            ForEach(b.record.marks){m in
                HStack{Button(m.parts.first?.ref ?? "…"){b.reveal(m.parts)}; Image(systemName:m.underline == true ? "underline":"highlighter").foregroundStyle(Color(nsColor:(m.tint ?? .yellow).color));Spacer();tool("trash","Delete Note"){b.remove(m)}}
                Text(m.note).textSelection(.enabled)
                ForEach(m.parts.indices,id:\.self){i in Reference(b:b,a:m.parts[i])}
                Divider()
            }
        }}
    }
    var contents:some View{
        ScrollView{LazyVStack(alignment:.leading,spacing:12){
            if b.outline.isEmpty{
                Text("No embedded outline").foregroundStyle(.secondary)
                ForEach(1...b.doc.pageCount,id:\.self){n in Button("Page \(n)"){b.jump(n)}}
            }else{
                ForEach(b.outline.indices,id:\.self){i in Button(b.outline[i].0){b.push();b.pdf.go(to:b.outline[i].1)}}
            }
        }.buttonStyle(.plain).frame(maxWidth:.infinity,alignment:.leading)}
    }
    @ViewBuilder var search:some View{
        TextField("Search this PDF and press Return",text:$b.query).focused($active).onSubmit{b.search()}
        ScrollView{LazyVStack(alignment:.leading,spacing:10){
            ForEach(b.results.indices,id:\.self){i in
                let a=b.results[i]
                Button{b.reveal([a])}label:{
                    HStack{Text(a.ref).foregroundStyle(jade);Text(snippet(a)).lineLimit(3).multilineTextAlignment(.leading)}
                }.buttonStyle(.plain)
                Divider()
            }
        }}
    }
    func snippet(_ a:Passage)->String{
        guard let str=b.doc.page(at:a.page)?.string as NSString? else{return a.text}
        let start=max(0,a.range.location-28)
        return clean(str.substring(with:NSRange(location:start,length:min(str.length-start,80))))
    }
}
