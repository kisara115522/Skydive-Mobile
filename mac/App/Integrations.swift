import AppKit
import CoreAudio
import Security
import ApplicationServices

enum AudioDevices {
    static let micUID = "io.github.kisara115522.SkydiveMobile.Mic"
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    }

    static func uid(_ device: AudioObjectID) -> String? {
        guard device != 0 else { return nil }
        var property = address(kAudioDevicePropertyDeviceUID)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static func lookup(_ name: String) -> AudioObjectID? {
        var property = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system,&property,0,nil,&size) == noErr, size>0 else { return nil }
        var devices = [AudioObjectID](repeating: 0, count: Int(size)/MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system,&property,0,nil,&size,&devices) == noErr else { return nil }
        return devices.first { uid($0) == name }
    }

    static var current: String? {
        var property = address(kAudioHardwarePropertyDefaultInputDevice)
        var value: AudioObjectID = 0
        var size = UInt32(MemoryLayout.size(ofValue:value))
        guard AudioObjectGetPropertyData(system,&property,0,nil,&size,&value) == noErr else { return nil }
        return uid(value)
    }

    static func select(_ name:String) -> Bool {
        guard var device=lookup(name) else { return false }
        var property=address(kAudioHardwarePropertyDefaultInputDevice)
        let size=UInt32(MemoryLayout.size(ofValue:device))
        return AudioObjectSetPropertyData(system,&property,0,nil,size,&device) == noErr
    }
}

enum DesktopClick {
    static func point(in bounds:CGRect, x:Double, y:Double) -> CGPoint? {
        guard !bounds.isEmpty, (0...1).contains(x), (0...1).contains(y) else {return nil}
        return CGPoint(x:min(bounds.maxX-1,bounds.minX+x*bounds.width),
                       y:min(bounds.maxY-1,bounds.minY+y*bounds.height))
    }

    static func send(on display:CGDirectDisplayID,x:Double,y:Double) -> Bool {
        guard CGDisplayIsActive(display) != 0, AXIsProcessTrusted(), CGPreflightPostEventAccess(),
              let point=point(in:CGDisplayBounds(display),x:x,y:y),
              let down=CGEvent(mouseEventSource:nil,mouseType:.leftMouseDown,mouseCursorPosition:point,mouseButton:.left),
              let up=CGEvent(mouseEventSource:nil,mouseType:.leftMouseUp,mouseCursorPosition:point,mouseButton:.left)
              else {return false}
        down.flags=[];up.flags=[]
        down.post(tap:.cghidEventTap)
        up.post(tap:.cghidEventTap)
        return true
    }
}

@MainActor
enum Sky {
    static let bundleID = "com.openai.sky.dive"
    static let chatID = "com.openai.codex"
    static func signed(_ url: URL, _ identifier: String) -> Bool {
        guard Bundle(url:url)?.bundleIdentifier == identifier else { return false }
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let policy="anchor apple generic and certificate leaf[subject.OU] = \"2DC432GLL2\" and identifier \"\(identifier)\""
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess,
              SecRequirementCreateWithString(policy as CFString, [], &requirement) == errSecSuccess,
              let code, let requirement else {return false}
        return SecStaticCodeCheckValidity(code,[],requirement) == errSecSuccess
    }

    static var chat: URL? {
        let candidates=[NSWorkspace.shared.urlForApplication(withBundleIdentifier:chatID),
            URL(fileURLWithPath:"/Applications/ChatGPT.app"),URL(fileURLWithPath:"/Applications/Codex.app")]
        return candidates.compactMap{$0}.first { signed($0,chatID) }
    }
    static var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier:bundleID).first {
            guard let url=$0.bundleURL else { return false }
            return signed(url,bundleID)
        }
    }
    static var panelVisible: Bool {
        guard let app=running else {return false}
        return hasWindow(app.processIdentifier)
    }

    static func launch() async -> (Bool,String) {
        let existing=running
        var urls: [URL] = []
        if let url=existing?.bundleURL {urls.append(url)}
        urls.append(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/skydive/Skydive.app"))
        if let chat=chat {
            if NSRunningApplication.runningApplications(withBundleIdentifier:chatID).isEmpty {
                let config=NSWorkspace.OpenConfiguration()
                config.activates=false
                do { _ = try await NSWorkspace.shared.openApplication(at:chat,configuration:config) }
                catch { return (false,"无法启动 Mac 上的 ChatGPT。") }
            }
            urls.append(chat.appendingPathComponent("Contents/Resources/Skydive.app"))
        }
        guard let url=urls.first(where:{ signed($0,bundleID) }) else {
            return (false,"没有找到已签名的 Skydive，请在 Mac 更新并打开 ChatGPT。")
        }
        let config=NSWorkspace.OpenConfiguration()
        config.activates=true
        do {
            let app=try await NSWorkspace.shared.openApplication(at:url,configuration:config)
            for _ in 0..<20 {
                try? await Task.sleep(nanoseconds:100_000_000)
                if app.isTerminated || hasWindow(app.processIdentifier) {break}
            }
            guard !app.isTerminated else {return (false,"Skydive 已退出，请检查 Mac 上的 ChatGPT。")}
            let visible=hasWindow(app.processIdentifier)
            return (visible,visible ? "Skydive 窗口已出现，请确认语音状态。":"Skydive 进程已启动，尚未确认窗口。请查看 Mac 画面。")
        } catch {return (false,"Mac 无法打开 Skydive。")}
    }

    static func hasWindow(_ pid: pid_t) -> Bool {
        let rows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]]
        return rows?.contains { row in
            (row[kCGWindowOwnerPID as String] as? Int32)==pid && (row[kCGWindowAlpha as String] as? Double ?? 0)>0
        } ?? false
    }

    // Only a unique, visible and explicitly labelled button in the signed Skydive app.
    // Voice controls never fall back to global keystrokes or coordinates.
    private static let startNames = Set(["speak to skydive","与 skydive 对话","对 skydive 说话",
        "start voice mode","start voice","start listening",
        "start voice connection","开始语音","开启语音模式","开始监听","开始语音对话","启动语音模式"])
    private static let endNames = Set(["end voice connection","end voice mode","end voice",
        "stop listening","stop voice mode","结束语音连接","结束语音","停止监听","结束语音对话","结束语音模式"])
    private static func attr(_ el: AXUIElement,_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el,name as CFString,&value) == .success else {return nil}
        return value
    }
    private static func buttons(_ pid: pid_t) -> [(AXUIElement,Bool)] {
        let app=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.18)
        var nodes=attr(app,kAXWindowsAttribute) as? [AXUIElement] ?? []
        var results=[(AXUIElement,Bool)]()
        let until=ProcessInfo.processInfo.systemUptime+1
        var limit=256
        while let node=nodes.popLast(),limit>0,ProcessInfo.processInfo.systemUptime<until {
            limit-=1
            if (attr(node,kAXRoleAttribute) as? String)==kAXButtonRole,
               (attr(node,kAXEnabledAttribute) as? Bool)==true {
                let labels=[kAXTitleAttribute,kAXDescriptionAttribute,kAXHelpAttribute].compactMap {
                    (attr(node,$0) as? String)?.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
                }
                let starts=labels.contains { startNames.contains($0) }
                let ends=labels.contains { endNames.contains($0) }
                if starts != ends { results.append((node,starts)) }
            }
            if let children=attr(node,kAXChildrenAttribute) as? [AXUIElement] {
                nodes.append(contentsOf:children.prefix(256))
            }
        }
        return results
    }

    // Only the user's explicit shortcut command may post this fixed chord.
    static func optionSpace() -> (Bool,String) {
        guard running != nil else {return (false,"请先在 Mac 启动 Skydive。")}
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            return (false,"请在 Mac 为 Skydive Mobile 开启辅助功能。")
        }
        guard let down=CGEvent(keyboardEventSource:nil,virtualKey:49,keyDown:true),
              let up=CGEvent(keyboardEventSource:nil,virtualKey:49,keyDown:false)
              else {return (false,"无法发送快捷键。")}
        down.flags = .maskAlternate
        up.flags = .maskAlternate
        down.post(tap:.cghidEventTap)
        up.post(tap:.cghidEventTap)
        return (true,"已发送 ⌥ 空格，请查看 Skydive 状态。")
    }

    static func voice(start:Bool) async -> (Bool,String) {
        guard AXIsProcessTrusted() else { return (false,"请先在 Mac 为 Skydive Mobile 开启辅助功能。") }
        guard let app=running,hasWindow(app.processIdentifier) else { return (false,"请先打开 Skydive 窗口。") }
        let matches=buttons(app.processIdentifier)
        guard matches.count==1,let (button,willStart)=matches.first else {
            return (false,"未找到唯一的语音按钮，未点击。请在 Mac 确认。")
        }
        guard start==willStart else { return (true,start ? "语音按钮显示已开启。":"语音按钮显示已关闭。") }
        guard AXUIElementPerformAction(button,kAXPressAction as CFString) == .success else {
            return (false,"Skydive 没有接受语音操作。")
        }
        try? await Task.sleep(nanoseconds:550_000_000)
        var after=buttons(app.processIdentifier)
        for _ in 0..<6 {
            if after.count==1,after[0].1 != start {break}
            try? await Task.sleep(nanoseconds:150_000_000)
            after=buttons(app.processIdentifier)
        }
        guard after.count==1,after[0].1 != start else {
            return (false,"已点击，未能确认监听状态。请查看画面，勿重复操作。")
        }
        return (true,start ? "Skydive 语音按钮已切换为开启。":"Skydive 语音按钮已切换为关闭。")
    }
}
