import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    private var item:NSStatusItem!
    private var window:NSWindow!
    private let host=HostModel()
    private var tokens=[NSObjectProtocol]()

    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.accessory)
        let content=NSHostingView(rootView:Dashboard(model:host))
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:492,height:590),
            styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window.title="Skydive Mobile"
        window.isReleasedWhenClosed=false
        window.delegate=self
        window.appearance=NSAppearance(named:.darkAqua)
        window.contentView=content
        window.center()
        if CommandLine.arguments.contains("--self-check") {
            let checks=[Dashboard.qr("test") != nil,
                FileManager.default.isExecutableFile(atPath:Bundle.main.bundlePath+"/Contents/Helpers/RelayHost.app/Contents/MacOS/RelayHost"),
                FileManager.default.isExecutableFile(atPath:Bundle.main.bundlePath+"/Contents/Helpers/capture")]
            print("Mac app ready: \(checks.allSatisfy{$0}); signed Skydive process: \(Sky.running != nil); virtual input: \(host.hasMic)")
            exit(checks.contains(false) ? 1:0)
        }
        if let i=CommandLine.arguments.firstIndex(of:"--preview"),CommandLine.arguments.count>i+1 {
            // Only render the host's own idle panel. No pairing token or screen content.
            content.layoutSubtreeIfNeeded()
            guard let bitmap=content.bitmapImageRepForCachingDisplay(in:content.bounds) else {exit(1)}
            content.cacheDisplay(in:content.bounds,to:bitmap)
            guard let data=bitmap.representation(using:.png,properties:[:]) else {exit(1)}
            do {try data.write(to:URL(fileURLWithPath:CommandLine.arguments[i+1]));exit(0)} catch {exit(2)}
        }
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.target=self
        item.button?.action=#selector(clicked)
        item.button?.sendAction(on:[.leftMouseUp,.rightMouseUp])
        host.statusChanged={ [weak self] state in self?.setIcon(state) }
        setIcon("off")
        let menu=NSMenu()
        let app=NSMenuItem()
        let actions=NSMenu()
        actions.addItem(withTitle:"退出 Skydive Mobile",action:#selector(NSApp.terminate(_:)),keyEquivalent:"q")
        app.submenu=actions;menu.addItem(app)
        let edit=NSMenuItem()
        let edits=NSMenu(title:"编辑")
        edits.addItem(withTitle:"拷贝",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.submenu=edits;menu.addItem(edit)
        NSApp.mainMenu=menu
        let center=NSWorkspace.shared.notificationCenter
        observe(center,NSWorkspace.willSleepNotification){$0.suspend(sleep:true)}
        observe(center,NSWorkspace.didWakeNotification){$0.suspend(sleep:false)}
        observe(center,NSWorkspace.sessionDidResignActiveNotification){$0.suspend(locked:true)}
        observe(center,NSWorkspace.sessionDidBecomeActiveNotification){$0.suspend(locked:false)}
        let screen=DistributedNotificationCenter.default()
        observe(screen,Notification.Name("com.apple.screenIsLocked")){$0.suspend(locked:true)}
        observe(screen,Notification.Name("com.apple.screenIsUnlocked")){$0.suspend(locked:false)}
        host.startOnLogin()
        if !host.started {show()}
    }
    private func observe(_ center:NotificationCenter,_ name:Notification.Name,_ action:@escaping @MainActor (HostModel)->Void) {
        tokens.append(center.addObserver(forName:name,object:nil,queue:.main){[weak self] _ in
            Task { @MainActor in if let self {action(self.host)} }
        })
    }
    private func setIcon(_ state:String) {
        let active=state=="connected" || state=="talk"
        let icon=NSApp.applicationIconImage!
        let image=NSImage(size:NSSize(width:22,height:22),flipped:false) { rect in
            icon.draw(in:rect)
            if active {
                let dot=NSBezierPath(ovalIn:NSRect(x:14,y:1,width:7,height:7))
                NSColor.black.withAlphaComponent(0.8).setStroke()
                dot.lineWidth=2
                dot.stroke()
                (state=="talk" ? NSColor.systemOrange : NSColor.systemMint).setFill()
                dot.fill()
            }
            return true
        }
        image.isTemplate=false
        item.button?.image=image
        item.button?.setAccessibilityLabel("Skydive Mobile")
        item.button?.toolTip=state=="talk" ? "Skydive Mobile · 正在送音" :
            active ? "Skydive Mobile · 正在共享屏幕":"Skydive Mobile"
    }
    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu=NSMenu()
            let showItem=menu.addItem(withTitle:"打开主机",action:#selector(show),keyEquivalent:"")
            showItem.target=self
            if host.started {
                let stop=menu.addItem(withTitle:"停止共享",action:#selector(stopNow),keyEquivalent:"")
                stop.target=self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle:"退出",action:#selector(NSApp.terminate(_:)),keyEquivalent:"q")
            item.menu=menu;item.button?.performClick(nil);item.menu=nil
        } else if window.isVisible && window.isKeyWindow {window.close()}
        else {show()}
    }
    @objc private func stopNow(){host.stop()}
    @objc private func show(){
        host.refresh()
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        show();return true
    }
    func applicationDidBecomeActive(_ notification:Notification){host.refresh()}
    func windowWillClose(_ notification:Notification){host.hideCode()}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        if host.started {
            host.onStopped={sender.reply(toApplicationShouldTerminate:true)}
            host.stop(explicit:false)
            return .terminateLater
        }
        host.restoreInput()
        return .terminateNow
    }
}

@main struct SkydiveMobile {
    @MainActor static func main() {
        signal(SIGPIPE,SIG_IGN)
        let app=NSApplication.shared,delegate=AppDelegate()
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
