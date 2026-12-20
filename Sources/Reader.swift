import SwiftUI
import PDFKit

struct BarAction:View {
    var icon:String
    var label:String
    var hint:String
    var selected=false
    var showLabel=false
    var swatch:NSColor?
    var action:()->Void
    @State private var over=false
    @Environment(\.isEnabled) var enabled
    var body:some View{
        Button(action:action){
            HStack(spacing:6){
                Image(systemName:icon).font(.system(size:15,weight:.medium)).frame(width:19,height:20)
                    .overlay(alignment:.bottom){
                        if let swatch{RoundedRectangle(cornerRadius:1.5).fill(Color(nsColor:swatch)).frame(width:18,height:3).offset(y:2)}
                    }
                if showLabel{Text(label).lineLimit(1).fixedSize()}
            }.padding(.horizontal,showLabel ? 9:6).frame(height:31)
                .foregroundStyle(selected ? Color.accentColor:Color.primary)
                .background(selected ? Color.accentColor.opacity(0.13):Color.primary.opacity(over && enabled ? 0.065:0),in:RoundedRectangle(cornerRadius:7))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(hint).accessibilityLabel(label)
        .onHover{over=$0}
    }
}
struct Reader:View {
    @ObservedObject var type=Typography.shared
    @ObservedObject var b:Book
    @State var number=""
    @FocusState var enteringPage:Bool
    var divider:some View{Divider().frame(height:20).padding(.horizontal,7)}
    var body:some View {
        VStack(spacing:0){
            GeometryReader{g in
                HStack(spacing:3){
                    BarAction(icon:"sidebar.left",label:"Contents",hint:"Contents  ⌘D",selected:b.panel == .outline){b.toggle(.outline)}
                    BarAction(icon:"folder",label:"Open",hint:"Open PDF  ⌘O"){app.choose()}
                    BarAction(icon:"magnifyingglass",label:"Find",hint:"Find  ⌘F",selected:b.panel == .search){b.toggle(.search)}
                    divider
                    BarAction(icon:"arrow.uturn.backward",label:"Back",hint:"Return to Reading Position  ⌘["){b.back()}.disabled(b.trail.isEmpty)
                    BarAction(icon:"chevron.left",label:"Previous",hint:"Previous Page"){b.jump(b.page-1)}.disabled(b.page==1)
                    TextField("",text:Binding(get:{enteringPage ? number:String(b.page)},set:{number=$0}))
                        .textFieldStyle(.plain).focused($enteringPage).multilineTextAlignment(.center)
                        .frame(width:37,height:23).background(Color(nsColor:.textBackgroundColor),in:RoundedRectangle(cornerRadius:5))
                        .overlay(RoundedRectangle(cornerRadius:5).stroke(.primary.opacity(0.12)))
                        .onSubmit{b.jump(Int(number) ?? b.page);enteringPage=false;b.window?.makeFirstResponder(b.pdf)}
                        .onChange(of:enteringPage){if !enteringPage{number=""}}
                        .onChange(of:b.page){if enteringPage{enteringPage=false;number=""}}.accessibilityLabel("Page Number")
                    Text("/  \(b.doc.pageCount)").foregroundStyle(.secondary).fixedSize()
                    BarAction(icon:"chevron.right",label:"Next",hint:"Next Page"){b.jump(b.page+1)}.disabled(b.page==b.doc.pageCount)
                    divider
                    BarAction(icon:"minus",label:"Zoom Out",hint:"Zoom Out  ⌘-"){b.pdf.zoomOut(nil)}
                    Menu{
                        Button("Fit Width"){b.width()}
                        Button("Fit Page"){b.pdf.autoScales=true}
                        Divider()
                        ForEach([50,75,100,125,150,200,300],id:\.self){value in
                            Button("\(value)%"){b.pdf.scaleFactor=CGFloat(value)/100}
                        }
                    }label:{HStack(spacing:4){Text("\(b.zoom)%");Image(systemName:"chevron.down").font(.system(size:9))}.frame(width:62)}
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Zoom and Fit")
                    BarAction(icon:"plus",label:"Zoom In",hint:"Zoom In  ⌘="){b.pdf.zoomIn(nil)}
                    Spacer(minLength:8)
                    markup(g.size.width)
                    divider
                    BarAction(icon:"quote.bubble",label:"Ask",hint:"Ask About This PDF  ⌘J",selected:b.panel == .ask,showLabel:g.size.width>=865){b.toggle(.ask)}
                }.padding(.horizontal,14).frame(height:50).font(type.ui(14,true))
            }.frame(height:50)
            Divider()
            HStack(spacing:0){
                CanvasView(b:b).frame(maxWidth:.infinity,maxHeight:.infinity)
                if let panel=b.panel{
                    Divider()
                    Inspector(b:b,panel:panel).frame(width:346).background(Color(nsColor:.controlBackgroundColor))
                }
            }
        }.font(type.ui()).onChange(of:type.latin){b.layoutText()}.onChange(of:type.chinese){b.layoutText()}
    }
    @ViewBuilder func markup(_ width:CGFloat)->some View{
        HStack(spacing:0){
            BarAction(icon:"highlighter",label:"Highlight",hint:"Highlight Selection or Start Highlighting  ⌘K",selected:b.mode == .highlight,showLabel:width>=1080,swatch:b.tint.color){b.highlight()}
            Menu{
                ForEach(Tint.allCases,id:\.self){color in
                    Button{b.tint=color}label:{
                        if b.tint==color{Label(color.rawValue.capitalized,systemImage:"checkmark")}else{Text(color.rawValue.capitalized)}
                    }
                }
            }label:{Image(systemName:"chevron.down").font(.system(size:10)).frame(width:15,height:25)}
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Highlight and Underline Color")
        }
        BarAction(icon:"underline",label:"Underline",hint:"Underline Selection or Start Underlining  ⌘U",selected:b.mode == .underline,showLabel:width>=1080){b.highlight(.underline)}
        BarAction(icon:"textbox",label:"Add Text",hint:"Click on the Page to Add Text  ⌘T",selected:b.mode == .text,showLabel:width>=1080){b.changeTool(.text)}
        BarAction(icon:"note.text",label:"Notes",hint:"Notes  ⌘M",selected:b.panel == .notes,showLabel:width>=1220){b.toggle(.notes)}
        BarAction(icon:"quote.opening",label:"Copy Citation",hint:"Copy Selection with Page Number"){b.copyCitation()}.disabled(b.pdf.currentSelection?.string?.isEmpty != false)
        if width>=850 { BarAction(icon:"textformat",label:"Fonts",hint:"Reading Fonts  ⌘,"){app.fonts()} }
    }
}
