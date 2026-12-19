import SwiftUI
import PDFKit

struct ChatView:View{
    @ObservedObject var b:Book
    @ObservedObject var type=Typography.shared
    @FocusState private var typing:Bool
    @FocusState private var commenting:UUID?
    var body:some View{
        VStack(alignment:.leading,spacing:9){
            Divider()
            conversation
            if b.retry != nil && !b.busy{
                HStack{
                    Button("Retry"){b.reviewing=b.retry}
                    Button("Settings"){b.openPanel(.settings)}
                }
            }
            if !b.focus.isEmpty && b.pdf.currentSelection != nil{
                Button{b.attachSelection(from:b)}label:{Label("Add selection with comment",systemImage:"plus.bubble")}.buttonStyle(.link)
            }
            composer.disabled(b.preparing)
            if b.preparing{Button("Stop preparing"){b.stop()}}
        }.sheet(item:$b.reviewing){req in SendReview(b:b,request:req)}
        .onAppear{commenting=b.focusClip;typing=b.focusClip==nil}
        .onChange(of:b.focusMessage){typing=true}
        .onChange(of:b.focusClip){_,value in if let value{commenting=value}}
    }
    var conversation:some View{
        ScrollViewReader{proxy in
            ScrollView{
                LazyVStack(alignment:.leading,spacing:20){
                    if b.turns.isEmpty && b.clips.isEmpty{
                        VStack(alignment:.leading,spacing:10){
                            Text("Ask about your paper").font(type.ui(18,true))
                            Text("Select a passage and click Ask, or attach a PDF below. Add a comment to each source before you send.").lineSpacing(3).foregroundStyle(.secondary)
                            Button("DeepSeek settings"){b.openPanel(.settings)}.buttonStyle(.link)
                        }.padding(.top,16)
                    }
                    ForEach(b.turns){turn in ConversationTurn(b:b,t:turn)}
                    Color.clear.frame(height:1).id("bottom")
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
            }
            .onChange(of:b.turns.last?.exchange.answer){proxy.scrollTo("bottom",anchor:.bottom)}
            .onChange(of:b.turns.last?.finished){proxy.scrollTo("bottom",anchor:.bottom)}
            .onAppear{proxy.scrollTo("bottom",anchor:.bottom)}
        }
    }
    var composer:some View{
        VStack(alignment:.leading,spacing:9){
            if !b.clips.isEmpty{
                ScrollViewReader{proxy in
                    ScrollView{
                        VStack(spacing:8){
                            ForEach($b.clips){$item in
                                VStack(alignment:.leading,spacing:4){
                                    HStack(spacing:6){
                                        Image(systemName:item.wholeFile ? "doc":"quote.opening").foregroundStyle(jade)
                                        Text(item.label).font(type.ui(12,true)).lineLimit(1).truncationMode(.middle)
                                        Spacer(minLength:0)
                                        tool("xmark","Remove Attachment"){b.clips.removeAll{$0.id==item.id}}
                                    }
                                    if !item.wholeFile{Text(item.excerpt).lineLimit(2).font(type.ui(13)).foregroundStyle(.secondary).help(item.excerpt)}
                                    TextField("Add a comment…",text:$item.comment,axis:.vertical)
                                        .textFieldStyle(.plain).lineLimit(1...4).focused($commenting,equals:item.id)
                                        .onSubmit{typing=true}
                                }.padding(.horizontal,10).padding(.bottom,9).padding(.top,3)
                                    .background(jade.opacity(0.065),in:RoundedRectangle(cornerRadius:9)).id(item.id)
                            }
                        }
                    }.frame(height:min(218,CGFloat(b.clips.count)*108))
                    .onChange(of:b.focusClip){_,value in if let value{proxy.scrollTo(value,anchor:.bottom)}}
                    .onAppear{if let id=b.focusClip{proxy.scrollTo(id,anchor:.bottom)}}
                }
            }
            TextField(b.turns.isEmpty ? "Ask a question…":"Ask a follow-up…",text:$b.question,axis:.vertical)
                .textFieldStyle(.plain).lineLimit(2...6).focused($typing).onSubmit{b.submit()}
                .padding(.horizontal,4).padding(.top,4)
            HStack(spacing:8){
                Menu{
                    Button("Attach PDFs…"){b.pickFiles()}
                    Button("Add Selection"){b.attachSelection(from:b)}.disabled(b.pdf.currentSelection==nil)
                    Button("Add Page \(b.page)"){b.attachPage()}
                    Button("Add Entire Document"){b.addClip(Clip(url:b.url,wholeFile:true))}
                    Divider()
                    Toggle("Include Recent History",isOn:$b.history).disabled(b.busy)
                } label:{Image(systemName:"plus").font(.system(size:16,weight:.medium)).frame(width:25,height:25)}
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Attachments and History")
                Text(b.clips.isEmpty ? (b.turns.isEmpty || !b.history ? "No PDF attached":"Recent history") : "\(b.clips.count) attached")
                    .foregroundStyle(.secondary).font(type.ui(12))
                Spacer()
                if b.busy{Button("Stop"){b.stop()}}
                else{
                    Button{b.submit()}label:{Image(systemName:"arrow.up").font(.system(size:16,weight:.semibold)).foregroundStyle(.white).frame(width:30,height:30).background(jade,in:Circle())}
                        .buttonStyle(.plain).help("Review and Send").accessibilityLabel("Review and Send")
                }
            }
        }.padding(10).background(Color(nsColor:.textBackgroundColor),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(Color.primary.opacity(0.16)))
            .onDrop(of:["public.file-url"],isTargeted:nil){providers in
                for provider in providers{
                    _=provider.loadObject(ofClass:URL.self){url,_ in
                        if let u=url,u.isFileURL,u.pathExtension.lowercased()=="pdf"{
                            DispatchQueue.main.async{b.addClip(Clip(url:u,wholeFile:true))}
                        }
                    }
                }
                return true
            }
    }
}

struct ConversationTurn:View{
    let b:Book,t:Turn
    @ObservedObject var type=Typography.shared
    var body:some View{
        VStack(alignment:.leading,spacing:10){
            VStack(alignment:.leading,spacing:7){
                ForEach(t.exchange.materials,id:\.tag){m in
                    Text(m.clip.label).font(type.ui(12,true)).foregroundStyle(jade).lineLimit(1).truncationMode(.middle)
                    if !m.clip.wholeFile{Text(m.clip.excerpt).font(type.ui(12)).foregroundStyle(.secondary).lineLimit(2).help(m.clip.excerpt)}
                    if !m.clip.comment.isEmpty{Text(m.clip.comment)}
                }
                Text(t.exchange.question)
            }.textSelection(.enabled).padding(12).background(Color.secondary.opacity(0.10),in:RoundedRectangle(cornerRadius:15))
                .frame(maxWidth:.infinity,alignment:.trailing).padding(.leading,18)
            Text("Assistant  ·  "+t.model).font(type.ui(12,true)).foregroundStyle(.secondary)
            if t.exchange.answer.isEmpty && t.error.isEmpty{ProgressView().controlSize(.small)}
            Text(t.exchange.answer).lineSpacing(3).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
            if !t.error.isEmpty{Text(t.error).foregroundStyle(.secondary)}
            if !t.refs.isEmpty{
                HStack{
                    Text("Verified quotes").font(type.ui(13,true)).foregroundStyle(jade)
                    Spacer()
                    tool("doc.on.doc","Copy Citations"){clipboard(t.refs.map{"“\($0.passage.text)” — \($0.url.lastPathComponent), \($0.passage.ref)"}.joined(separator:"\n\n"))}
                    if t.refs.contains(where:{$0.url==b.url}){
                        tool("bookmark","Save to This PDF’s Notes"){
                            b.mark(t.refs.filter{$0.url==b.url}.map(\.passage),"DeepSeek · "+t.exchange.question+"\n"+t.exchange.answer)
                        }
                    }
                }
                ForEach(t.refs){hit in
                    if hit.url==b.url{Reference(b:b,a:hit.passage)}
                    else{
                        Button{b.follow(hit)}label:{
                            VStack(alignment:.leading,spacing:5){
                                Text(hit.url.lastPathComponent+" · "+hit.passage.ref+" ↗").font(type.ui(12,true)).foregroundStyle(jade)
                                Text(clean(hit.passage.text)).fixedSize(horizontal:false,vertical:true)
                            }.padding(10).background(jade.opacity(0.06),in:RoundedRectangle(cornerRadius:10))
                        }.buttonStyle(.plain)
                    }
                }
            }else if t.finished && !t.exchange.materials.isEmpty{Text("No verified quotes.").foregroundStyle(.secondary)}
            if t.miss>0{Text("\(t.miss) unverified quotes hidden.").foregroundStyle(.secondary)}
        }
    }
}

struct SendReview:View{
    @ObservedObject var b:Book
    let request:Request
    var body:some View{
        VStack(alignment:.leading,spacing:12){
            Text("Send to DeepSeek?").font(Typography.shared.ui(21,true))
            Text("\(request.model)  ·  \(request.current.materials.count) new attachments  ·  \(request.previous.count) earlier turns")
            Text("Charges may apply. The text below will be sent, including comments and any earlier attachments in the conversation.").foregroundStyle(.secondary)
            if request.skipped>0{Text("Skipped \(request.skipped) pages without readable text.")}
            ReviewText(text:request.preview)
                .background(Color(nsColor:.textBackgroundColor),in:RoundedRectangle(cornerRadius:9))
            HStack{
                Text("\(request.preview.utf8.count) UTF-8 bytes").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel"){b.reviewing=nil}.keyboardShortcut(.cancelAction)
                Button("Send"){b.send(request)}.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }.padding(22).frame(width:560,height:495).font(Typography.shared.ui())
    }
}

private struct ReviewText:NSViewRepresentable {
    let text:String
    func makeNSView(context:Context)->NSScrollView {
        let view=NSTextView.scrollableTextView()
        if let t=view.documentView as? NSTextView{
            t.isEditable=false
            t.isRichText=false
            t.font=Typography.shared.native()
            t.textContainerInset=NSSize(width:10,height:10)
            t.string=text
        }
        return view
    }
    func updateNSView(_ view:NSScrollView,context:Context){}
}
