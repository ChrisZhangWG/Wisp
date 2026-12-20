import PDFKit

enum MarkupMode { case read, highlight, underline, text }
extension Book {
    var boxes:[PageText]{record.boxes ?? []}
    func changeTool(_ next:MarkupMode){
        window?.makeFirstResponder(pdf)
        mode = mode == next ? .read:next
        pdf.window?.invalidateCursorRects(for:pdf)
        if mode != .read{pdf.clearSelection();focus=[]}
    }
    func highlight(_ tool:MarkupMode = .highlight){
        let parts=pieces(pdf.currentSelection,doc)
        if parts.isEmpty{changeTool(tool)}
        else{mark(parts,"",underline:tool == .underline);mode = .read}
    }
    func finishSelection(){
        let a=pieces(pdf.currentSelection,doc)
        guard !a.isEmpty else{return}
        if mode == .highlight || mode == .underline {mark(a,"",underline:mode == .underline)}
        else {focus=a;status=""}
    }
    func copyCitation(){
        let parts=pieces(pdf.currentSelection,doc)
        if !parts.isEmpty{clipboard(citation(parts))}
        else{NSSound.beep()}
    }
    func toggle(_ kind:Panel){
        if kind == .ask && panel == .ask && !pieces(pdf.currentSelection,doc).isEmpty{ask();return}
        if panel == kind{panel=nil;fitAfterLayout();window?.makeFirstResponder(pdf)}
        else{if kind == .ask{ask()}else{openPanel(kind)}}
    }
    func placeText(_ location:CGPoint){
        guard let p=pdf.page(for:location,nearest:false) else{return}
        let point=pdf.convert(location,to:p)
        let box=PageText(page:doc.index(for:p),point:point,text:"")
        mode = .read
        pdf.window?.invalidateCursorRects(for:pdf)
        record.boxes=boxes+[box]
        layoutText()
        fields[box.id]?.begin()
    }
    func deleteText(_ id:UUID){
        if boxes.contains(where:{$0.id==id && !$0.text.isEmpty}) {checkpointMarkup()}
        fields.removeValue(forKey:id)?.removeFromSuperview()
        record.boxes=boxes.filter{$0.id != id}
        save()
    }
    func showText(_ item:PageText){
        guard let p=doc.page(at:item.page) else{return}
        push()
        pdf.go(to:NSRect(x:item.point.x-8,y:item.point.y-35,width:120,height:60),on:p)
        layoutText()
    }
    func layoutText(){
        guard !placing, pdf.document != nil, !boxes.isEmpty || !fields.isEmpty else{return}
        placing=true
        defer{placing=false}
        let pages=Set(pdf.visiblePages.map{doc.index(for:$0)})
        var keep=Set<UUID>()
        for item in boxes where pages.contains(item.page){
            guard let p=doc.page(at:item.page) else{continue}
            let field=fields[item.id] ?? PageField(self,item)
            if field.superview==nil{fields[item.id]=field;pdf.addSubview(field,positioned:.above,relativeTo:nil)}
            keep.insert(item.id)
            field.position(item,p)
        }
        for (id,v) in fields where !keep.contains(id){
            if v.currentEditor() != nil {window?.makeFirstResponder(pdf)}
            if boxes.contains(where:{$0.id==id && !$0.text.isEmpty}) {checkpointMarkup()}
        fields.removeValue(forKey:id)?.removeFromSuperview()
        }
    }
}

// Only visible pages own fields. Store the upper left corner in PDF coordinates.
final class PageField:NSTextField,NSTextFieldDelegate {
    weak var owner:Book?
    let id:UUID
    var original=""
    var editing=false
    init(_ book:Book,_ item:PageText){
        id=item.id;owner=book
        super.init(frame:.zero)
        stringValue=item.text;delegate=self
        isBordered=false;isBezeled=false;drawsBackground=true
        backgroundColor=NSColor.white.withAlphaComponent(0.94)
        textColor=NSColor(calibratedRed:0.08,green:0.22,blue:0.53,alpha:1)
        isEditable=true;isSelectable=true;focusRingType = .none
        lineBreakMode = .byWordWrapping;maximumNumberOfLines=0
        wantsLayer=true
        layer?.cornerRadius=3
    }
    required init?(coder:NSCoder){fatalError()}
    func position(_ item:PageText,_ page:PDFPage){
        guard let pdf=owner?.pdf else{return}
        let anchor=pdf.convert(item.point,from:page)
        let area=pdf.convert(page.bounds(for:pdf.displayBox),from:page)
        let scale=pdf.scaleFactor
        let face=Typography.shared.native(11*scale)
        if font != face{font=face}
        let maxWidth=min(area.width,245*scale)
        let width=min(maxWidth,max(editing ? 120*scale:18,ceil((stringValue as NSString).size(withAttributes:[.font:face]).width)+12))
        let height=ceil(cell?.cellSize(forBounds:NSRect(x:0,y:0,width:width,height:10000)).height ?? 18)+3
        let x=max(area.minX,min(anchor.x,area.maxX-width))
        let y=max(area.minY,min(anchor.y-height,area.maxY-height))
        frame=NSRect(x:x,y:y,width:width,height:height)
    }
    func begin(){
        guard let b=owner else{return}
        original=stringValue;editing=true
        layer?.borderWidth=1;layer?.borderColor=NSColor.controlAccentColor.cgColor
        backgroundColor = .white;drawsBackground=true
        b.layoutText();selectText(nil)
    }
    override func mouseDown(with event:NSEvent){
        if editing{super.mouseDown(with:event);return}
        guard let b=owner,let i=b.boxes.firstIndex(where:{$0.id==id}),let p=b.doc.page(at:b.boxes[i].page) else{return}
        let start=b.pdf.convert(b.pdf.convert(event.locationInWindow,from:nil),to:p)
        let origin=b.boxes[i].point, area=p.bounds(for:b.pdf.displayBox)
        var moved=false
        while let e=window?.nextEvent(matching:[.leftMouseDragged,.leftMouseUp]){
            if e.type == .leftMouseUp{break}
            let end=b.pdf.convert(b.pdf.convert(e.locationInWindow,from:nil),to:p)
            if !moved && hypot(end.x-start.x,end.y-start.y)<2{continue}
            moved=true
            b.record.boxes?[i].point=CGPoint(x:min(area.maxX,max(area.minX,origin.x+end.x-start.x)),y:min(area.maxY,max(area.minY,origin.y+end.y-start.y)))
            b.layoutText()
        }
        if moved{var old=b.record;old.boxes?[i].point=origin;b.checkpointMarkup(old);b.save()}else{begin()}
    }
    func controlTextDidChange(_ obj:Notification){owner?.layoutText()}
    func control(_ control:NSControl,textView:NSTextView,doCommandBy selector:Selector)->Bool{
        if selector == #selector(NSResponder.cancelOperation(_:)){
            stringValue=original;textView.string=original
            window?.makeFirstResponder(owner?.pdf);return true
        }
        if selector == #selector(NSResponder.insertNewline(_:)){
            window?.makeFirstResponder(owner?.pdf);return true
        }
        return false
    }
    func controlTextDidEndEditing(_ obj:Notification){commit()}
    func commit(){
        guard editing,let b=owner,let i=b.boxes.firstIndex(where:{$0.id==id}) else{return}
        editing=false;backgroundColor=NSColor.white.withAlphaComponent(0.94);layer?.borderWidth=0
        if stringValue.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty{b.deleteText(id)}
        else{
            if b.boxes[i].text != stringValue {
                var old=b.record
                if b.boxes[i].text.isEmpty {old.boxes?.remove(at:i)}
                b.checkpointMarkup(old)
            }
            b.record.boxes?[i].text=stringValue;b.layoutText();b.save()}
    }
}
