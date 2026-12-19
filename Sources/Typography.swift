import SwiftUI
import CoreText

/// The cascade is part of the font descriptor. It applies to editable controls
/// too, without replacing attributed text on every Chinese IME keystroke.
final class Typography:ObservableObject {
    static let shared=Typography()
    static let roman="Allo-Regular",han="STSongti-SC-Regular"
    let defaults:UserDefaults
    @Published private(set) var latin:String
    @Published private(set) var chinese:String
    private var cache=[String:NSFont]()
    init(){
        if let path=testing{
            defaults=UserDefaults(suiteName:"local.Folio.test."+digest(path))!
        }else{defaults = .standard}
        latin=defaults.string(forKey:"romanFace") ?? Self.roman
        chinese=defaults.string(forKey:"hanFace") ?? Self.han
    }
    func use(_ english:String,_ zh:String){
        cache.removeAll()
        latin=english;chinese=zh
        defaults.set(english,forKey:"romanFace");defaults.set(zh,forKey:"hanFace")
    }
    func reset(){use(Self.roman,Self.han)}
    func supports(_ name:String,han:Bool)->Bool{
        guard let f=NSFont(name:name,size:14) else{return false}
        return (han ? "中文原文":"AaZz0123456789").unicodeScalars.allSatisfy{f.coveredCharacterSet.contains($0)}
    }
    func native(_ size:CGFloat=14,_ strong:Bool=false)->NSFont{
        let key="\(size)-\(strong)"
        if let f=cache[key]{return f}
        let regular=supports(latin,han:false) ? NSFont(name:latin,size:size)! : NSFont.systemFont(ofSize:size)
        let zh=supports(chinese,han:true) ? NSFont(name:chinese,size:size)! : NSFont(name:"PingFangSC-Regular",size:size) ?? NSFont.systemFont(ofSize:size)
        let face:NSFont
        if !strong{face=regular}
        else if latin==Self.roman,let semibold=NSFont(name:"Allo-SemiBold",size:size){face=semibold}
        else{face=NSFontManager.shared.convert(regular,toHaveTrait:.boldFontMask)}
        let desc=face.fontDescriptor.addingAttributes([.cascadeList:[zh.fontDescriptor]])
        let value=NSFont(descriptor:desc,size:size) ?? face
        cache[key]=value
        return value
    }
    func ui(_ size:CGFloat=14,_ strong:Bool=false)->Font{Font(native(size,strong) as CTFont)}
}

struct FontChooser:View{
    @ObservedObject var type=Typography.shared
    @State var find=""
    @State var pickingHan=false
    @State var faces=[String]()
    @State var warning=""
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            Text("Reading Fonts").font(type.ui(23,true))
            Text("Choose fonts for controls, notes and answers. PDF pages keep their original fonts.").foregroundStyle(.secondary)
            HStack(spacing:12){
                face(false,"English & Numbers",type.latin)
                face(true,"Chinese",type.chinese)
            }
            VStack(alignment:.leading,spacing:6){
                Text("Evidence   01").font(type.ui(19,true))
                Text("A note in the margin, page 12.").font(type.ui(17))
            }.padding(15).frame(maxWidth:.infinity,alignment:.leading).background(jade.opacity(0.07),in:RoundedRectangle(cornerRadius:12))
            TextField("Search installed fonts",text:$find).textFieldStyle(.roundedBorder)
            if !warning.isEmpty{Text(warning).foregroundStyle(.orange)}
            ScrollView{
                LazyVStack(alignment:.leading,spacing:2){
                    ForEach(faces.filter{find.isEmpty || $0.localizedCaseInsensitiveContains(find)},id:\.self){name in
                        Button{
                            guard type.supports(name,han:pickingHan) else{warning="This font lacks required characters.";return}
                            if !pickingHan && type.supports(name,han:true){warning="Choose a Latin font without Chinese glyphs to keep the two fonts independent.";return}
                            warning="";type.use(pickingHan ? type.latin:name,pickingHan ? name:type.chinese)
                        }label:{
                            HStack{Text(name);Spacer();if name==(pickingHan ? type.chinese:type.latin){Image(systemName:"checkmark")}}.padding(6).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack{Button("Restore Defaults"){type.reset();find="";warning=""};Spacer();Button("Done"){app.fontWindow?.close()}.buttonStyle(.borderedProminent)}
        }.padding(24).font(type.ui()).tint(jade).onAppear{faces=NSFontManager.shared.availableFonts.sorted()}
    }
    func face(_ zh:Bool,_ label:String,_ name:String)->some View{
        Button{pickingHan=zh;find="";warning=""}label:{
            VStack(alignment:.leading,spacing:4){
                Text(label).font(type.ui(12,true)).foregroundStyle(.secondary)
                Text(type.supports(name,han:zh) ? name:"System fallback").lineLimit(1).minimumScaleFactor(0.75)
            }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background((zh==pickingHan ? jade:Color.secondary).opacity(0.10),in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).stroke(zh==pickingHan ? jade:.clear))
        }.buttonStyle(.plain)
    }
}
