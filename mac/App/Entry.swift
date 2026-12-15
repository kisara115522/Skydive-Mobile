import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    private var item:NSStatusItem!
    private var window:NSWindow!
    private let host=HostModel()
    private var permissionWatch: Task<Void,Never>?
    private var tokens=[NSObjectProtocol]()

    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.accessory)
        let content=NSHostingView(rootView:Dashboard(model:host))
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:492,height:590),
            styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window.title="Skydive Mobile"
        window.isReleasedWhenClosed=false
        window.hidesOnDeactivate=false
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
        window.setFrameAutosaveName("SkydiveMobileDashboard")
        let returning=PermissionReturn.pending() != nil
        PermissionReturn.clear()
        host.awaitingPermission={ [weak self] kind in self?.watchPermission(kind) }
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.target=self
        item.button?.action=#selector(clicked)
        item.button?.sendAction(on:[.leftMouseUp,.rightMouseUp])
        host.statusChanged={ [weak self] state in self?.setIcon(state) }
        setIcon("off")
        buildMenu()
        host.languageChanged={ [weak self] in
            guard let self else {return}
            self.buildMenu()
            self.setIcon(self.host.speaking ? "talk" : self.host.active.isEmpty ? "waiting":"connected")
        }
        let center=NSWorkspace.shared.notificationCenter
        observe(center,NSWorkspace.willSleepNotification){$0.suspend(sleep:true)}
        observe(center,NSWorkspace.didWakeNotification){$0.suspend(sleep:false)}
        observe(center,NSWorkspace.sessionDidResignActiveNotification){$0.suspend(locked:true)}
        observe(center,NSWorkspace.sessionDidBecomeActiveNotification){$0.suspend(locked:false)}
        let screen=DistributedNotificationCenter.default()
        observe(screen,Notification.Name("com.apple.screenIsLocked")){$0.suspend(locked:true)}
        observe(screen,Notification.Name("com.apple.screenIsUnlocked")){$0.suspend(locked:false)}
        host.startOnLogin()
        if !host.started || returning || UserDefaults.standard.bool(forKey:"setupOpen") {show()}
    }

    private func buildMenu() {
        let menu=NSMenu()
        let app=NSMenuItem()
        let actions=NSMenu()
        actions.addItem(withTitle:tr("退出 Skydive Mobile"),action:#selector(quit),keyEquivalent:"q").target=self
        app.submenu=actions;menu.addItem(app)
        let edit=NSMenuItem()
        let edits=NSMenu(title:tr("编辑"))
        edits.addItem(withTitle:tr("拷贝"),action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.submenu=edits;menu.addItem(edit)
        NSApp.mainMenu=menu
    }
    @objc private func quit() {
        cancelPermissionWatch()
        NSApp.terminate(nil)
    }
    private func cancelPermissionWatch() {
        permissionWatch?.cancel()
        permissionWatch=nil
        PermissionReturn.clear()
    }
    private func watchPermission(_ kind: PermissionReturn.Kind) {
        cancelPermissionWatch()
        let request=PermissionReturn(kind:kind,page:host.visiblePage,requested:Date())
        request.save()
        permissionWatch=Task { [weak self] in
            while !Task.isCancelled {
                do {try await Task.sleep(nanoseconds:700_000_000)} catch {return}
                guard let self,PermissionReturn.pending() != nil else {return}
                guard self.window.isVisible, self.host.visiblePage==request.page else {
                    self.cancelPermissionWatch()
                    return
                }
                let granted:Bool
                switch kind {
                case .screen: granted=CGPreflightScreenCaptureAccess()
                case .accessibility: granted=AXIsProcessTrusted()
                case .localNetwork: granted=NSApp.isActive
                }
                guard granted else {continue}
                // Return once to the same tab. Never approve a system prompt.
                self.host.refresh()
                if !NSApp.isActive && NSWorkspace.shared.frontmostApplication?.bundleIdentifier=="com.apple.systempreferences" {
                    self.show()
                }
                if kind != .screen {PermissionReturn.clear()}
                return
            }
        }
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
        item.button?.toolTip=state=="talk" ? tr("Skydive Mobile · 正在送音") :
            active ? tr("Skydive Mobile · 正在共享屏幕"):"Skydive Mobile"
    }
    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu=NSMenu()
            let showItem=menu.addItem(withTitle:tr("打开主机"),action:#selector(show),keyEquivalent:"")
            showItem.target=self
            if host.started {
                let stop=menu.addItem(withTitle:tr("停止共享"),action:#selector(stopNow),keyEquivalent:"")
                stop.target=self
            }
            menu.addItem(.separator())
            menu.addItem(withTitle:tr("退出"),action:#selector(quit),keyEquivalent:"q").target=self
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
    func windowWillClose(_ notification:Notification){
        cancelPermissionWatch()
        host.hideCode()
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        // Some macOS releases offer Quit instead of Quit & Reopen. During
        // this short, explicit setup flow only, check the grant in a fresh process.
        if PermissionReturn.pending()?.kind == .screen, window.isVisible,
           let binary=Bundle.main.executableURL {
            let check=Process()
            check.executableURL=binary
            check.arguments=["--return-after-screen-grant",String(getpid())]
            try? check.run()
        }
        if host.started {
            host.onStopped={sender.reply(toApplicationShouldTerminate:true)}
            host.stop(explicit:false)
            return .terminateLater
        }
        host.restoreInput(confirmed:false)
        return .terminateNow
    }
}

@main struct SkydiveMobile {
    @MainActor static func main() {
        if CommandLine.arguments.count==3, CommandLine.arguments[1]=="--return-after-screen-grant",
           let parent=Int32(CommandLine.arguments[2]), parent>1 {
            for _ in 0..<50 {
                if kill(parent,0) != 0 {break}
                Thread.sleep(forTimeInterval:0.1)
            }
            guard kill(parent,0) != 0,PermissionReturn.pending()?.kind == .screen,
                  CGPreflightScreenCaptureAccess() else {return}
            // Launch Services coalesces this with the system's own reopen.
            NSWorkspace.shared.open(Bundle.main.bundleURL)
            return
        }
        signal(SIGPIPE,SIG_IGN)
        let app=NSApplication.shared,delegate=AppDelegate()
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
