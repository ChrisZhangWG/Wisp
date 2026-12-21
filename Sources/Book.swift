import SwiftUI
import PDFKit

let testing=ProcessInfo.processInfo.environment["WISP_TEST"] ?? ProcessInfo.processInfo.environment["FOLIO_TEST"]
let jade=Color(red:0.06,green:0.42,blue:0.37)
func clean(_ s:String)->String{s.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")}
enum Panel {case review,ask,search,outline,notes,settings}
func clipboard(_ str:String){
    NSPasteboard.general.clearContents();NSPasteboard.general.setString(str,forType:.string)
}
final class PaperView:PDFView {
    weak var book:Book?
    override func acceptsFirstMouse(for event:NSEvent?)->Bool{book?.mode == .text || super.acceptsFirstMouse(for:event)}
    override func hitTest(_ point:NSPoint)->NSView?{
        let hit=super.hitTest(point)
        if book?.mode == .text,hit != nil,!(hit is NSScroller){return self}
        return hit
    }
    override func resetCursorRects(){
        super.resetCursorRects()
        if book?.mode == .text {addCursorRect(visibleRect,cursor:.crosshair)}
    }
    override func keyDown(with event:NSEvent){
        if event.keyCode==53,let b=book,b.mode != .read{b.changeTool(.read);return}
        super.keyDown(with:event)
    }
    override func menu(for event:NSEvent)->NSMenu? {
        let menu=super.menu(for:event) ?? NSMenu()
        guard let b=book,!pieces(currentSelection,b.doc).isEmpty else{return menu}
        if !menu.items.isEmpty{menu.addItem(.separator())}
        for title in ["Highlight","Underline","Copy Citation","Add Comment to Chat","Ask"] + (app.chatTarget != nil && app.chatTarget !== b ? ["Add to Other Chat"] : []) {
            let item=menu.addItem(withTitle:title,action:#selector(contextAction(_:)),keyEquivalent:"")
            item.target=self
        }
        return menu
    }
    @objc private func contextAction(_ item:NSMenuItem){
        switch item.title{
        case "Highlight":book?.highlight()
        case "Underline":book?.highlight(.underline)
        case "Copy Citation":book?.copyCitation()
        case "Add to Other Chat":
            if let b=book,let target=app.chatTarget{target.attachSelection(from:b);target.window?.makeKeyAndOrderFront(nil)}
        default:book?.ask()
        }
    }
    override func mouseUp(with event:NSEvent){
        super.mouseUp(with:event)
        book?.finishSelection()
    }
    override func mouseDown(with event:NSEvent){
        if book?.mode == .text{book?.placeText(convert(event.locationInWindow,from:nil));return}
        if event.modifierFlags.contains(.option),let p=page(for:convert(event.locationInWindow,from:nil),nearest:false){
            let start=convert(convert(event.locationInWindow,from:nil),to:p)
            while let e=window?.nextEvent(matching:[.leftMouseDragged,.leftMouseUp]){
                let end=convert(convert(e.locationInWindow,from:nil),to:p)
                currentSelection=p.selection(for:NSRect(x:min(start.x,end.x),y:min(start.y,end.y),width:abs(start.x-end.x),height:abs(start.y-end.y)))
                if e.type == .leftMouseUp{break}
            }
            book?.finishSelection();return
        }
        if book?.panel == nil{book?.focus=[]}
        super.mouseDown(with:event)
        if NSEvent.pressedMouseButtons & 1 == 0, currentSelection != nil{book?.finishSelection()}
    }
}
final class Book:ObservableObject {
    let pdf=PaperView(),doc:PDFDocument,url:URL,file:URL
    weak var window:NSWindow?
    @Published var page=1; @Published var zoom=100; @Published var panel:Panel?; @Published var mode:MarkupMode = .read; @Published var focus=[Passage]()
    @Published var question=""; @Published var model="deepseek-flash"; @Published var turns=[Turn](); @Published var busy=false; @Published var status=""; @Published var record=Record()
    @Published var query=""; @Published var results=[Passage](); @Published var outline=[(String,PDFDestination)](); @Published var note=""; @Published var trail=[Spot]()
    var inFlight:Request?
    @Published var retry:Request?
    @Published var proposals=[Suggestion]()
    @Published var clips=[Clip]()
    @Published var history=true
    @Published var reviewing:Request?
    @Published var preparing=false
    @Published var focusClip:UUID?
    @Published var focusMessage=UUID()
    @Published var tint:Tint = Tint(rawValue:UserDefaults.standard.string(forKey:"markupColor") ?? "") ?? .yellow {
        didSet {if testing == nil {UserDefaults.standard.set(tint.rawValue,forKey:"markupColor")}}
    }
    let edits=UndoManager()
    func checkpointMarkup(_ old:Record?=nil){
        let before=old ?? record
        edits.registerUndo(withTarget:self){book in
            book.checkpointMarkup()
            for h in book.rendered.values.joined(){h.page?.removeAnnotation(h)}
            book.rendered.removeAll()
            for f in book.fields.values{f.removeFromSuperview()}
            book.fields.removeAll()
            book.record.marks=before.marks; book.record.boxes=before.boxes
            for mark in before.marks {book.paint(mark)}
            book.layoutText();book.save()
        }
        edits.setActionName("Markup")
    }
    var fields=[UUID:PageField]()
    var placing=false
    let textRenderer=TextRenderer()
    var checkpoint:DispatchWorkItem?
    var rendered=[UUID:[PDFAnnotation]](),job:Task<Void,Never>?,scan:Task<Void,Never>?
    var scroll:NSScrollView?{pdf.documentView?.enclosingScrollView}
    init(_ u:URL,_ d:PDFDocument){
        url=u;doc=d;edits.levelsOfUndo=40
        let dir=testing.map{URL(fileURLWithPath:$0)} ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Folio/Books")
        try? FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        file=dir.appendingPathComponent(digest(u.standardizedFileURL.path)+".json")
        if let data=try? Data(contentsOf:file),let saved=try? JSONDecoder().decode(Record.self,from:data){record=saved}
        pdf.book=self;pdf.displayMode = .singlePageContinuous;pdf.displaysPageBreaks=true
        pdf.backgroundColor=NSColor(calibratedRed:0.917,green:0.925,blue:0.918,alpha:1)
        pdf.minScaleFactor=0.25;pdf.maxScaleFactor=8
        NotificationCenter.default.addObserver(self,selector:#selector(sync),name:.PDFViewPageChanged,object:pdf)
        NotificationCenter.default.addObserver(self,selector:#selector(sync),name:.PDFViewScaleChanged,object:pdf)
    }
    func start(){
        pdf.document=doc;pdf.autoScales=true
        for m in record.marks {paint(m)}
        width()
        DispatchQueue.main.async { [weak self] in
            guard let self, pdf.document != nil else{return}
            pdf.layoutDocumentView()
            if let s=record.spot{restore(s)}
            else if let v=pdf.documentView,let sc=scroll{
                sc.contentView.scroll(to:CGPoint(x:0,y:v.isFlipped ? 0:max(0,v.bounds.height-sc.contentView.bounds.height)))
                sc.reflectScrolledClipView(sc.contentView)
            }
        }
        if let clip=scroll?.contentView{
            clip.postsBoundsChangedNotifications=true
            NotificationCenter.default.addObserver(self,selector:#selector(scheduleSave),name:NSView.boundsDidChangeNotification,object:clip)
        }
        sync()
    }
    @objc func scheduleSave(){
        textRenderer.refresh(pdf);layoutText()
        checkpoint?.cancel()
        let item=DispatchWorkItem{[weak self] in self?.remember()}
        checkpoint=item
        DispatchQueue.main.asyncAfter(deadline:.now()+0.75,execute:item)
    }
    func remember(){
        guard pdf.document != nil,let position=spot() else{return}
        sync();record.spot=position
        save()
    }
    // PDFKit can keep currentPage at a previous destination when the clip
    // view is restored directly. Resolve the visible sheet for scope and UI.
    var visibleNumber:Int{
        let point=CGPoint(x:pdf.bounds.midX,y:pdf.bounds.midY)
        guard let p=pdf.page(for:point,nearest:true) ?? pdf.currentPage else{return page}
        let i=doc.index(for:p)
        return i>=0 && i<doc.pageCount ? i+1:page
    }
    @objc func sync(){
        guard pdf.document != nil else{return}
        textRenderer.refresh(pdf);layoutText()
        let n=visibleNumber;if n != page{page=n}
        let z=Int((pdf.scaleFactor*100).rounded());if zoom != z{zoom=z}
    }
    func width(){
        guard let p=pdf.currentPage ?? doc.page(at:0) else{return}
        let w=p.bounds(for:pdf.displayBox)
        pdf.autoScales=false;pdf.scaleFactor=min(2.1,max(0.3,(pdf.bounds.width-36)/(p.rotation%180==0 ? w.width:w.height)))
    }
    func spot()->Spot?{
        guard let v=pdf.documentView,let p=pdf.page(for:CGPoint(x:pdf.bounds.midX,y:pdf.bounds.maxY-10),nearest:true) ?? pdf.currentPage else{return nil}
        let r=pdf.convert(v.visibleRect,from:v)
        return Spot(page:doc.index(for:p),point:pdf.convert(CGPoint(x:r.minX,y:r.maxY),to:p),scale:pdf.scaleFactor,fit:pdf.autoScales)
    }
    func restore(_ s:Spot){
        guard let p=doc.page(at:s.page) else{return}
        pdf.autoScales=s.fit;if !s.fit{pdf.scaleFactor=s.scale}
        pdf.layoutDocumentView()
        guard let v=pdf.documentView,let sc=scroll else{return}
        let pt=v.convert(pdf.convert(s.point,from:p),from:pdf)
        sc.contentView.scroll(to:CGPoint(x:pt.x,y:pt.y-(v.isFlipped ? 0:sc.contentView.bounds.height)))
        sc.reflectScrolledClipView(sc.contentView);sync()
        DispatchQueue.main.async{[weak self] in self?.sync()}
    }
    func push(){if let s=spot(){trail=Array(trail.suffix(19))+[s]}}
    func back(){if let s=trail.popLast(){pdf.highlightedSelections=[];restore(s)}}
    func jump(_ n:Int){if n>0,n<=doc.pageCount,let p=doc.page(at:n-1){push();pdf.go(to:p)}}
    func reveal(_ a:[Passage]){
        let selections=a.compactMap{$0.select(doc)}
        guard let s=selections.first,let p=s.pages.first else{status="The source has changed. This passage could not be located.";return}
        push();pdf.clearSelection()
        for sel in selections {sel.color=NSColor.systemOrange.withAlphaComponent(0.53)}
        pdf.highlightedSelections=selections
        let b=s.bounds(for:p)
        pdf.go(to:b.insetBy(dx:-12,dy:-42),on:p)
        sync()
    }
    func picked(){
        let a=pieces(pdf.currentSelection,doc)
        if !a.isEmpty{focus=a;status=""}
    }
    func openPanel(_ kind:Panel){
        mode = .read;window?.invalidateCursorRects(for:pdf);status=""
        if kind == .ask{app.chatTarget=self}
        let opening=panel==nil
        panel=kind
        if opening{fitAfterLayout()}
        if kind == .outline && outline.isEmpty{
            func walk(_ node:PDFOutline,_ indent:String){
                if let d=node.destination ?? (node.action as? PDFActionGoTo)?.destination {outline.append((indent+(node.label ?? "…"),d))}
                for i in 0..<node.numberOfChildren{if let c=node.child(at:i){walk(c,indent+"  ")}}
            }
            if let root=doc.outlineRoot{walk(root,"")}
        }
    }
    func fitAfterLayout(){
        let original=spot()
        DispatchQueue.main.async{[weak self] in
            guard let self else{return}
            window?.contentView?.layoutSubtreeIfNeeded()
            width()
            if var s=original{
                s.scale=pdf.scaleFactor;s.fit=false;s.point.x = -10
                restore(s)
            }
            if let sel=pdf.currentSelection,let p=sel.pages.first{
                pdf.go(to:sel.bounds(for:p).insetBy(dx:-4,dy:-100),on:p)
            }
        }
    }
    func ask(){
        openPanel(.ask)
        if !pieces(pdf.currentSelection,doc).isEmpty{attachSelection(from:self)}
        else{focusMessage=UUID()}
    }
    func save(){
        do{try JSONEncoder().encode(record).write(to:file,options:.atomic)}
        catch{status="Could not save. "+error.localizedDescription}
    }
    func close(){
        guard pdf.document != nil else{return};for f in Array(fields.values){f.commit()};fields.removeAll();checkpoint?.cancel();stop();scan?.cancel();remember()
        NotificationCenter.default.removeObserver(self);textRenderer.detach();pdf.highlightedSelections=[];pdf.document=nil;rendered.removeAll()
    }
    func paint(_ m:Mark){
        var ink=[PDFAnnotation]()
        for a in m.parts {
            guard let s=a.select(doc),let p=s.pages.first else{status="Some annotations could not be restored.";continue}
            for line in s.selectionsByLine(){
                let b=line.bounds(for:p)
                let h=PDFAnnotation(bounds:b,forType:m.underline == true ? .underline:.highlight,withProperties:nil)
                let color=(m.tint ?? .yellow).color
                h.color=m.underline == true ? (color.blended(withFraction:0.24,of:.black) ?? color):color.withAlphaComponent(0.52);if !m.note.isEmpty{h.contents=m.note}
                p.addAnnotation(h);ink.append(h)
            }
        }
        rendered[m.id]=ink
    }
    func mark(_ parts:[Passage],_ text:String,underline:Bool=false){
        guard !parts.isEmpty else{status="Select text or a verified quote first.";return}
        checkpointMarkup()
        let m=Mark(parts:parts,note:text,tint:tint,underline:underline)
        record.marks.insert(m,at:0);paint(m);pdf.clearSelection();focus=[];if text==note{note=""};status="Saved on this Mac";save()
    }
    func remove(_ m:Mark){
        checkpointMarkup()
        for h in rendered.removeValue(forKey:m.id) ?? []{h.page?.removeAnnotation(h)}
        record.marks.removeAll{$0.id==m.id};save()
    }
    func citation(_ a:[Passage])->String {
        let folder=url.deletingLastPathComponent()
        let key=folder.lastPathComponent
        let zotero=folder.deletingLastPathComponent().lastPathComponent=="storage" && key.range(of:"^[A-Z0-9]{8}$",options:.regularExpression) != nil
        return a.map{part in
            let link=zotero ? "zotero://open-pdf/library/items/\(key)?page=\(part.page+1)" : "\(url.absoluteString)#page=\(part.page+1)"
            return "> "+clean(part.text)+"\n\n[\(url.deletingPathExtension().lastPathComponent) · \(part.ref)](\(link))"
        }.joined(separator:"\n\n")
    }
    func search(){
        scan?.cancel();results=[];status=""
        let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
        if q.isEmpty{return}
        scan=Task{@MainActor [weak self] in
            guard let self else{return}
            for i in 0..<doc.pageCount{
                if Task.isCancelled{return}
                if let p=doc.page(at:i),let str=p.string as NSString? {
                    var r=NSRange(location:0,length:str.length)
                    while r.length>0 {
                        let match=str.range(of:q,options:.caseInsensitive,range:r)
                        if match.location==NSNotFound{break}
                        results.append(Passage(page:i,range:match,text:str.substring(with:match)))
                        if results.count>=200{status="Showing the first 200 matches";return}
                        r=NSRange(location:NSMaxRange(match),length:str.length-NSMaxRange(match))
                    }
                }
                await Task.yield()
            }
            status=results.isEmpty ? "No matches. Scans may need OCR.":"\(results.count) matches"
        }
    }
}
