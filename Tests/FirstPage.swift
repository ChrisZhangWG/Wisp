import Cocoa
func pause(_ n:Double){Thread.sleep(forTimeInterval:n)}
guard CommandLine.arguments.count==2 else{print("Usage: first FILE.pdf");exit(1)}
try FileManager.default.createDirectory(atPath:"Results",withIntermediateDirectories:true)
let app=URL(fileURLWithPath:"Folio.app")
let urls=[URL(fileURLWithPath:CommandLine.arguments[1])]
let cfg=NSWorkspace.OpenConfiguration()
cfg.activates=false;cfg.createsNewApplicationInstance=true;cfg.addsToRecentItems=false
cfg.arguments=["-NSQuitAlwaysKeepsWindows","NO","-ApplePersistenceIgnoreState","YES","-AppleWindowTabbingMode","always"]
cfg.environment=ProcessInfo.processInfo.environment.merging(["FOLIO_TEST":FileManager.default.currentDirectoryPath+"/Results/bench-\(UUID())"]){$1}
let start=ProcessInfo.processInfo.systemUptime
func now()->Double{ProcessInfo.processInfo.systemUptime-start}
var running:NSRunningApplication?
NSWorkspace.shared.open(urls,withApplicationAt:app,configuration:cfg){a,e in running=a;if let e{print(e);exit(1)}}
while running==nil && now()<30{RunLoop.current.run(until:Date().addingTimeInterval(0.005))}
guard let pid=running?.processIdentifier else{exit(1)}
print("PID",pid);fflush(stdout)
func shot()->Bool{
 let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]] ?? []
 guard let item=list.first(where:{$0["kCGWindowOwnerPID"] as? Int32==pid && $0["kCGWindowLayer"] as? Int==0}),let id=item["kCGWindowNumber"] as? Int else{return false}
 let p=Process();p.executableURL=URL(fileURLWithPath:"/usr/sbin/screencapture")
 let path="Results/first-\(pid).jpg"
 p.arguments=["-t","jpg","-x","-o","-l",String(id),path]
 try? p.run();p.waitUntilExit()
 guard p.terminationStatus==0,let im=NSImage(contentsOfFile:path)?.cgImage(forProposedRect:nil,context:nil,hints:nil) else{return false}
 var bytes=[UInt8](repeating:0,count:400*300)
 let c=CGContext(data:&bytes,width:400,height:300,bitsPerComponent:8,bytesPerRow:400,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
 c.interpolationQuality = .high;c.draw(im,in:CGRect(x:0,y:0,width:400,height:300))
 var ink=0
 for j in 55..<265{for i in 160..<315 where bytes[j*400+i]<175{ink+=1}}
 print("ink",ink,now())
 return ink>165
}

var found=false
while now()<12 {
    if shot(){found=true;break}
    pause(0.025)
}
print("visible",found,now())
running?.terminate()
