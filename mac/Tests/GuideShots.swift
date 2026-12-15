// Standalone, off-screen documentation renders. Uses the test executable's preferences.
// No host process, pairing registry, microphone, or desktop capture.
import SwiftUI

@main
struct GuideShots {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let directory=URL(fileURLWithPath:CommandLine.arguments[1])
        let model=HostModel()
        model.screens=[:]
        model.currentScreen="main"
        model.network="lan"
        model.mode="meter"
        model.usingMic=false
        model.hasMic=true
        model.access=false
        model.readyForScreen=false
        model.login=false
        model.allowActions=true
        model.allowClicks=false
        func save(_ name:String,_ page:Int=0) throws {
            let content=NSHostingView(rootView:Dashboard(model:model,page:page))
            let window=NSWindow(contentRect:NSRect(x:0,y:0,width:492,height:590),
                                styleMask:[.borderless],backing:.buffered,defer:false)
            window.contentView=content
            content.layoutSubtreeIfNeeded()
            let bitmap=content.bitmapImageRepForCachingDisplay(in:content.bounds)!
            content.cacheDisplay(in:content.bounds,to:bitmap)
            try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(name+".png"))
        }
        for i in [0,4] {
            UserDefaults.standard.set(i,forKey:"setupStep")
            try save("step-\(i)",4)
        }
        model.readyForScreen=true
        try save("host")
        UserDefaults.standard.set(2,forKey:"setupStep")
        try save("firewall",4)
        UserDefaults.standard.set(1,forKey:"setupStep")
        model.network="tailnet"
        try save("tailscale",4)
        model.networkAction="dns"
        model.error="私网已连接。选择「IP 直连」可直接配对。若要用域名，在 DNS 控制台开启 MagicDNS 和 HTTPS Certificates。"
        try save("https")
        precondition(GuideTopic.issue(model.error,action:model.networkAction)?.open=="dns")
        precondition(GuideTopic.issue(tr("未检测到手机麦克风"))?.open=="driver")
        precondition(GuideTopic.issue(tr("请先允许屏幕录制，并按系统提示重新打开应用。"))?.open=="screen")
        precondition(GuideTopic.all.count >= 18)
        model.network="headscale"
        model.directIP=""
        try save("headscale",4)
        try save("direct")
        model.network="lan"
        model.phase = .waiting
        try save("add")
        model.expires=Date().addingTimeInterval(300)
        model.pairLink="Skydive Mobile – demonstration only"
        try save("pair")
        model.pairLink=""
        model.phase = .stopped
        model.mode="mobile"
        try save("mic")
        try save("access",2)
        try save("remote",3)
    }
}
