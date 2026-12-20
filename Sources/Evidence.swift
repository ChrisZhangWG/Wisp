import PDFKit
import CryptoKit
import Security

struct Passage: Codable, Equatable {
    var page:Int, range:NSRange, text:String
    var ref:String { "p. \(page+1)" }
    func select(_ doc:PDFDocument) -> PDFSelection? {
        guard let p=doc.page(at:page),range.location>=0,range.length>0, NSMaxRange(range)<=p.numberOfCharacters,
              let s=p.selection(for:range),s.string==text,!s.bounds(for:p).isEmpty else{return nil}
        return s
    }
}
enum Tint:String,Codable,CaseIterable {
    case yellow,green,blue,pink
    var color:NSColor {
        switch self {
        case .yellow:return .systemYellow
        case .green:return .systemGreen
        case .blue:return .systemBlue
        case .pink:return .systemPink
        }
    }
}

struct PageText:Identifiable,Codable {
    var id=UUID()
    var page:Int
    var point:CGPoint
    var text:String
}

struct Mark:Codable,Identifiable {
    var id=UUID(); var parts:[Passage]; var note:String; var tint:Tint?=nil; var underline:Bool?=nil
}
struct Spot:Codable {var page:Int, point:CGPoint, scale:CGFloat, fit:Bool}
struct Record:Codable {
    var boxes:[PageText]?
    var spot:Spot?
    var marks=[Mark]()
}
func digest(_ text:String)->String {SHA256.hash(data:Data(text.utf8)).map{String(format:"%02x",$0)}.joined()}

func pieces(_ selection:PDFSelection?,_ doc:PDFDocument)->[Passage] {
    guard let s=selection else{return []}
    return s.pages.flatMap{p in (0..<s.numberOfTextRanges(on:p)).compactMap{i -> Passage? in
        let r=s.range(at:i,on:p)
        guard let t=p.selection(for:r)?.string,!t.isEmpty else{return nil}
        return Passage(page:doc.index(for:p),range:r,text:t)
    }}
}
// Only ignore whitespace and hyphenation at a physical line break.
// Map every retained UTF16 unit back to the original PDFKit character range.
struct Fold {
    var chars=[UInt16](), offsets=[Int]()
    init(_ text:String){
        let a=Array(text.utf16)
        for (i,c) in a.enumerated(){
            if [9,10,13,32,160].contains(c){continue}
            if c==45 && i+1<a.count && [10,13].contains(a[i+1]) {continue}
            chars.append(c); offsets.append(i)
        }
    }
    func hits(_ needle:String)->[NSRange]{
        let n=Fold(needle).chars
        guard n.count>=6,n.count<=chars.count else{return []}
        var found=[NSRange]()
        for i in 0...(chars.count-n.count) where chars[i]==n[0] && chars[i..<(i+n.count)].elementsEqual(n){
            found.append(NSRange(location:offsets[i],length:offsets[i+n.count-1]-offsets[i]+1))
            if found.count>1{break}
        }
        return found
    }
}
struct Quote:Codable { var page:Int, quote:String; var source:String?=nil }
struct Source {
    var page:Int,text:String,offset:Int=0
    var payload:String {"[PDF page \(page+1)]\n\(text)"}
}
func verify(_ q:Quote,_ sources:[Source],_ doc:PDFDocument)->Passage? {
    let matches=sources.filter{$0.page+1==q.page}.flatMap{src in
        Fold(src.text).hits(q.quote).map{NSRange(location:src.offset+$0.location,length:$0.length)}
    }
    guard matches.count==1,let r=matches.first,let p=doc.page(at:q.page-1),
          NSMaxRange(r)<=p.numberOfCharacters,let s=p.selection(for:r),let t=s.string,
          Fold(t).chars==Fold(q.quote).chars else{return nil}
    let lines=s.selectionsByLine()
    guard !lines.isEmpty,lines.allSatisfy({!$0.bounds(for:p).isEmpty}) else{return nil}
    return Passage(page:q.page-1,range:r,text:t)
}

enum Vault {
    static let base:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrAccount as String:"deepseek",kSecAttrService as String:"io.github.ChrisZhangWG.Folio"]
    static func save(_ key:String)->OSStatus{
        if key.isEmpty{return SecItemDelete(base as CFDictionary)}
        let edit=[kSecValueData as String:Data(key.utf8)]
        let status=SecItemUpdate(base as CFDictionary,edit as CFDictionary)
        if status != errSecItemNotFound{return status}
        return SecItemAdd(base.merging(edit){$1} as CFDictionary,nil)
    }
    static func read()->String?{
        var query=base;query[kSecReturnData as String]=true
        var result:CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary,&result)==errSecSuccess,let data=result as? Data else{return nil}
        return String(data:data,encoding:.utf8)
    }
}
struct Problem:LocalizedError {var errorDescription:String?; init(_ msg:String){errorDescription=msg}}
func delta(_ json:String)->String? {
    let root=try? JSONSerialization.jsonObject(with:Data(json.utf8)) as? [String:Any]
    let choices=root?["choices"] as? [[String:Any]]
    return (choices?.first?["delta"] as? [String:Any])?["content"] as? String
}
