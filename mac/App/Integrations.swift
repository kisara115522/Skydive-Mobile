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

    static func sendVoiceShortcut(_ shortcut: VoiceShortcut) -> (Bool,String) {
        guard running != nil else {return (false,"请先点「打开 Skydive」，再使用语音快捷键。")}
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            return (false,"请在 Mac「隐私与安全性 → 辅助功能」打开 Skydive Mobile。")
        }
        guard shortcut.send(post: { $0.post(tap:.cghidEventTap) }) else {
            return (false,"快捷键发送失败，请在 Mac 上操作。")
        }
        return (true,shortcut.receipt)
    }
}
