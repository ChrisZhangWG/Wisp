import SwiftUI
import PDFKit

struct Welcome:View{
    @ObservedObject var type=Typography.shared
    var body:some View{
        VStack(alignment:.leading,spacing:20){
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80).padding(.leading, -8)
            Text("Wisp").font(type.ui(52,true))
            Text("A lightweight PDF reader for people and their AI agents.").font(type.ui(20))
            HStack(spacing:14){
                Button("Open PDF   ⌘O"){app.choose()}.buttonStyle(.borderedProminent).tint(jade)

            }.controlSize(.large)
            Text("Drop a PDF here. Your notes stay on this Mac.").foregroundStyle(.secondary)
        }.font(type.ui()).padding(50).frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(nsColor:.controlBackgroundColor))
        .dropDestination(for:URL.self){urls,_ in urls.forEach{app.open($0)};return true}
    }
}
class Delegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    weak var chatTarget:Book?
    var books=[NSWindow:Book](),welcome:NSWindow?
    var current:Book?{NSApp.keyWindow.flatMap{books[$0]} ?? books.values.first}
    func applicationWillFinishLaunching(_ notification:Notification){
        let bar=NSMenu()
        func menu(_ title:String)->NSMenu{
            let m=NSMenu(title:title);let item=NSMenuItem();item.submenu=m;bar.addItem(item);return m
        }
        func add(_ m:NSMenu,_ t:String,_ k:String,_ sel:String){
            let i=m.addItem(withTitle:t,action:NSSelectorFromString(sel),keyEquivalent:k)
            if sel=="command:"{i.target=self}
        }
        let a=menu("Wisp")
        add(a,"Reading Fonts…",",","command:");add(a,"DeepSeek Settings","","command:");add(a,"Hide Wisp","h","hide:");add(a,"Quit Wisp","q","terminate:")
        let f=menu("File");add(f,"Open…","o","command:");add(f,"Close Tab","w","performClose:")
        let e=menu("Edit")
        for (n,k,s) in [("Undo","z","undo:"),("Redo","Z","redo:"),("Cut","x","cut:"),("Copy","c","copy:"),("Paste","v","paste:"),("Select All","a","selectAll:")]{add(e,n,k,s)}
        let v=menu("View")
        for (n,k) in [("Find","f"),("Contents","d"),("Ask","j"),("Back","["),("Zoom In","="),("Zoom Out","-"),("Fit Width","0"),("Previous Page","↑"),("Next Page","↓")]{add(v,n,k,"command:")}
        let markup=menu("Markup")
        for (n,k) in [("Highlight","k"),("Underline","u"),("Review Agent Markup…",""),("Add Text","t"),("Notes","m"),("Copy Citation","")]{add(markup,n,k,"command:")}
        let w=menu("Window");add(w,"Minimize","","performMiniaturize:");add(w,"Next Tab","}","selectNextTab:");add(w,"Previous Tab","{","selectPreviousTab:")
        NSApp.windowsMenu=w;NSApp.mainMenu=bar
    }
    @objc func command(_ sender:NSMenuItem){
        if sender.title=="Reading Fonts…"{fonts();return}
        if sender.title=="Open…"{choose();return}
        guard let b=current else{return}
        switch sender.title{
        case "Find":b.openPanel(.search)
        case "Contents":b.openPanel(.outline)
        case "Ask":b.ask()
        case "Highlight":b.highlight()
        case "Underline":b.highlight(.underline)
        case "Review Agent Markup…":b.reviewAgent()
        case "Add Text":b.changeTool(.text)
        case "Copy Citation":b.copyCitation()
        case "Notes":b.openPanel(.notes)
        case "Back":b.back()
        case "Zoom In":b.pdf.zoomIn(nil)
        case "Zoom Out":b.pdf.zoomOut(nil)
        case "Fit Width":b.width()
        case "Previous Page":b.jump(b.page-1)
        case "Next Page":b.jump(b.page+1)
        default:b.openPanel(.settings)
        }
    }
    func applicationDidFinishLaunching(_ n:Notification){
        if books.isEmpty{home()}
    }
    var fontWindow:NSWindow?
    func fonts(){
        if fontWindow==nil{
            let w=makeWindow(530,590)
            w.title="Wisp · Fonts";w.minSize=CGSize(width:480,height:510)
            w.contentView=NSHostingView(rootView:FontChooser());fontWindow=w
        }
        show(fontWindow!)
    }
    func home(){
        if welcome==nil{
            let w=makeWindow(680,460);w.title="Wisp";w.contentView=NSHostingView(rootView:Welcome());welcome=w
        }
        show(welcome!)
    }
    func makeWindow(_ width:CGFloat,_ height:CGFloat)->NSWindow{
        let screen=NSScreen.screens.first{$0.localizedName.contains("Built-in") || $0.localizedName=="Color LCD"} ?? NSScreen.main!
        let r=screen.visibleFrame
        let w=NSWindow(contentRect:NSRect(x:r.midX-width/2,y:r.midY-height/2-12,width:width,height:height),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        w.isReleasedWhenClosed=false;w.delegate=self;w.isRestorable=false;w.tabbingMode = .disallowed
        return w
    }
    func show(_ w:NSWindow){
        if testing==nil{w.makeKeyAndOrderFront(nil)}else{w.orderFrontRegardless()}
    }
    func choose(){
        let p=NSOpenPanel();p.allowedContentTypes=[.pdf];p.allowsMultipleSelection=true
        if p.runModal() == .OK{p.urls.forEach{open($0)}}
    }
    func application(_ sender:NSApplication,openFiles filenames:[String]){
        for f in filenames{open(URL(fileURLWithPath:f))}
        sender.reply(toOpenOrPrint:.success)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{if !flag{home()};return true}
    func open(_ u:URL){
        if let existing=books.first(where:{$0.value.url.standardizedFileURL==u.standardizedFileURL}){show(existing.key);return}
        guard let doc=PDFDocument(url:u),!doc.isLocked,doc.pageCount>0 else{
            let a=NSAlert();a.messageText="This file may be locked or damaged.";a.runModal();return
        }
        welcome?.close()
        let parent=current?.window
        let b=Book(u,doc),w=makeWindow(1150,766)
        w.tabbingMode = .preferred;w.tabbingIdentifier="WispReader"
        w.title=u.lastPathComponent;w.representedURL=u;w.minSize=CGSize(width:795,height:520)
        books[w]=b;b.window=w
        let host=NSHostingView(rootView:Reader(b:b));host.sizingOptions=[]
        w.contentView=host
        if let parent{parent.addTabbedWindow(w,ordered:.above)}
        show(w);host.layoutSubtreeIfNeeded();b.start();w.makeFirstResponder(b.pdf)
        #if CHECK
        runChecks(b)
        #endif
    }
    func windowWillReturnUndoManager(_ window:NSWindow)->UndoManager? {books[window]?.edits}
    func windowWillClose(_ n:Notification){
        guard let w=n.object as? NSWindow else{return}
        if w===welcome{welcome=nil};if w===fontWindow{fontWindow=nil}
        books.removeValue(forKey:w)?.close()
        w.contentView=nil
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{for b in books.values{b.remember()};return .terminateNow}
    func applicationWillTerminate(_ n:Notification){for b in books.values{b.close()}}
}
if let arg=CommandLine.arguments.dropFirst().first, ["--cli","--mcp","--help"].contains(arg) {
    AgentSession.run(arg)
}
let app=Delegate()
let application=NSApplication.shared
application.setActivationPolicy(.regular)
application.delegate=app
application.run()
