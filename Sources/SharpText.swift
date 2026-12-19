import PDFKit

/// Draw the existing FreeText appearance in window coordinates. PDFKit's
/// scrolling content can magnify a page-resolution bitmap of the annotation.
final class SharpText: NSView {
    weak var annotation: PDFAnnotation?
    var box: PDFDisplayBox = .cropBox
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let a = annotation, let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = a.bounds
        guard r.width > 0, r.height > 0 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setShouldAntialias(true)
        ctx.scaleBy(x: bounds.width / r.width, y: bounds.height / r.height)
        ctx.translateBy(x: -r.minX, y: -r.minY)
        a.draw(with: box, in: ctx)
    }
}

final class TextRenderer {
    private var active = [ObjectIdentifier: SharpText]()
    private let hidden = NSHashTable<PDFAnnotation>.weakObjects()
    private var updating = false
    // Only imported appearances are handled here. Folio's own highlight
    // additions do not invalidate this short-lived index.
    private var visible = [ObjectIdentifier: [PDFAnnotation]]()

    func refresh(_ pdf: PDFView) {
        guard !updating, pdf.document != nil, pdf.window != nil else { return }
        updating = true
        defer { updating = false }
        var previous = active
        active.removeAll(keepingCapacity: true)
        let pages = pdf.visiblePages.filter { $0.rotation == 0 }
        visible = visible.filter { entry in pages.contains { ObjectIdentifier($0) == entry.key } }
        for p in pages {
            let key = ObjectIdentifier(p)
            if visible[key] == nil {
                visible[key] = p.annotations.filter { $0.type == "FreeText" && $0.hasAppearanceStream }
            }
            for a in visible[key] ?? [] {
                guard a.shouldDisplay || hidden.contains(a) else { continue }
                let frame = pdf.convert(a.bounds, from: p)
                guard frame.intersects(pdf.bounds), frame.width.isFinite, frame.height.isFinite,
                      frame.width > 0, frame.height > 0, frame.width * frame.height < 2_000_000 else {
                    if a.shouldDisplay == false && frame.intersects(pdf.bounds) {
                        a.shouldDisplay = true
                        hidden.remove(a)
                    }
                    continue
                }
                let id = ObjectIdentifier(a)
                let view = previous.removeValue(forKey: id) ?? SharpText(frame: frame)
                if view.superview == nil {
                    view.annotation = a
                    view.box = pdf.displayBox
                    view.wantsLayer = true
                    view.layerContentsRedrawPolicy = .duringViewResize
                    pdf.addSubview(view, positioned: .above, relativeTo: nil)
                }
                if view.frame != frame {
                    view.frame = frame
                    view.needsDisplay = true
                }
                active[id] = view
                if a.shouldDisplay {
                    hidden.add(a)
                    a.shouldDisplay = false
                }
            }
        }
        for v in previous.values { v.removeFromSuperview() }
    }
    func detach() {
        updating = true
        for view in active.values { view.removeFromSuperview() }
        active.removeAll()
        for a in hidden.allObjects { a.shouldDisplay = true }
        hidden.removeAllObjects()
        visible.removeAll()
    }
}
