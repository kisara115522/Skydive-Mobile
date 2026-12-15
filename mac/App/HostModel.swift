import SwiftUI
import ServiceManagement
import ApplicationServices

@MainActor
final class HostModel: ObservableObject {
    enum Phase {case stopped, starting, waiting, connected, stopping}
    @Published var phase: Phase = .stopped
    @Published var error = ""
    @Published var note = ""
    @Published var pairLink = ""
    @Published var expires = Date.distantPast
    @Published var devices = [String]()
    @Published var active = ""
    @Published var speaking = false
    @Published var streaming = false
    @Published var readyForScreen = false
    @Published var access = false
    @Published var hasMic = false
    @Published var usingMic = false
    @Published var login = false
    @Published var currentScreen = "main" {didSet { defaults.set(currentScreen,forKey:"screen") }}
    @Published var width=1920 {didSet { defaults.set(width,forKey:"width") }}
    @Published var mode="meter" {didSet { defaults.set(mode,forKey:"mode") }}
    @Published var network="tailnet" {didSet { defaults.set(network,forKey:"network") }}
    @Published var launchSky=false {didSet { defaults.set(launchSky,forKey:"launchSky") }}
    @Published var switchMic=false {didSet { defaults.set(switchMic,forKey:"switchMic") }}
    @Published var allowActions=true {didSet { defaults.set(allowActions,forKey:"allowActions") }}
    @Published var allowClicks=false {
        didSet {
            defaults.set(allowClicks,forKey:"allowClicks")
            if online { send(allowClicks ? "clicks-on":"clicks-off") }
        }
    }
    private var sharedDisplay:CGDirectDisplayID = 0
    @Published var screens = [String:String]()
    private let defaults=UserDefaults.standard
    private var child: Process?
    private var handle: FileHandle?
    private var startingID=UUID()
    private var commandBusy=false
    private var restoreAfterStop=false
    var savedInput:Bool {defaults.string(forKey:"previousInput") != nil}
    private var wasRunning=false
    @Published private(set) var locked=false
    @Published private(set) var sharingDetected=false
    @Published private(set) var checkedSharing=false
    private var asleep=false
    @Published var language=AppLanguage.selection {
        didSet {
            AppLanguage.choose(language)
            languageChanged?()
        }
    }
    var languageChanged:(()->Void)?
    var visiblePage=0 {
        didSet {
            if let request=PermissionReturn.pending(), request.page != visiblePage {PermissionReturn.clear()}
        }
    }
    var awaitingPermission: ((PermissionReturn.Kind)->Void)?
    var statusChanged: ((String)->Void)?
    var onStopped: (() -> Void)?
    var started: Bool {phase != .stopped}
    var online: Bool {phase == .connected || phase == .waiting}
    var isPaired: Bool {!devices.isEmpty}

    init() {
        let d=defaults
        if let value=d.string(forKey:"screen"){currentScreen=value}
        if d.integer(forKey:"width")>0 {width=d.integer(forKey:"width")}
        if let value=d.string(forKey:"mode"){mode=value}
        if let value=d.string(forKey:"network"){network=value}
        launchSky=d.bool(forKey:"launchSky")
        switchMic=d.bool(forKey:"switchMic")
        allowClicks=d.bool(forKey:"allowClicks")
        allowActions=d.object(forKey:"allowActions") as? Bool ?? true
        refresh()
    }

    func refresh() {
        readyForScreen=CGPreflightScreenCaptureAccess()
        access=AXIsProcessTrusted()
        hasMic=AudioDevices.lookup(AudioDevices.micUID) != nil
        usingMic=AudioDevices.current==AudioDevices.micUID
        let state=SMAppService.mainApp.status
        login=state == .enabled || state == .requiresApproval
        var map=[String:String]()
        for s in NSScreen.screens {
            if let id=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                map[id.stringValue]=s.localizedName
            }
        }
        screens=map
        checkSharing()
    }

    func checkSharing() {
        Task {
            let available=await Task.detached(priority:.utility) { () -> Bool in
                let p=Process()
                p.executableURL=URL(fileURLWithPath:"/bin/launchctl")
                p.arguments=["print","system/com.apple.screensharing"]
                p.standardOutput=FileHandle.nullDevice
                p.standardError=FileHandle.nullDevice
                do {try p.run();p.waitUntilExit();return p.terminationStatus==0}
                catch {return false}
            }.value
            sharingDetected=available
            checkedSharing=true
        }
    }

    func openSharingSettings() {
        openSettings("com.apple.Sharing-Settings.extension",path:tr("通用 → 共享"))
    }

    func openSettings(_ pane:String,path:String) {
        guard let url=URL(string:"x-apple.systempreferences:"+pane), NSWorkspace.shared.open(url) else {
            error=tr("打开系统设置，选择")+path
            return
        }
    }

    func setLogin(_ value:Bool) {
        do {
            if value {try SMAppService.mainApp.register()}
            else {try SMAppService.mainApp.unregister()}
            refresh()
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {self.error=tr("请先将应用安装到“应用程序”，再到登录项中允许启动。")}
    }

    func startOnLogin() {
        let resume = CommandLine.arguments.contains("--resume")
        guard (login || resume) && defaults.bool(forKey:"resume") && readyForScreen else {return}
        start()
    }
    func suspend(locked lock:Bool?=nil, sleep:Bool?=nil) {
        if let lock {
            locked=lock
            if lock {pairLink="";speaking=false;streaming=false}
            send(lock ? "screen-lock":"screen-unlock")
        }
        if let sleep {asleep=sleep}
        if asleep {
            if online || phase == .starting {wasRunning=true;stop(explicit:false)}
        } else { resumeIfNeeded() }
    }
    private func resumeIfNeeded() {
        guard wasRunning && !asleep && !started else{return}
        wasRunning=false
        start()
    }

    func changeInput() {
        guard let old=AudioDevices.current else {error=tr("无法读取当前输入设备。");return}
        if old==AudioDevices.micUID {refresh();return}
        guard hasMic,AudioDevices.select(AudioDevices.micUID) else {error=tr("手机麦克风不可用，请检查驱动。");return}
        defaults.set(old,forKey:"previousInput")
        Task {
            try? await Task.sleep(nanoseconds:300_000_000)
            refresh()
            if started && !usingMic {error=tr("Mac 未切换到手机麦克风，请在系统设置中检查输入。")}
        }
    }

    func restoreInput(confirmed:Bool) {
        guard !started,let old=defaults.string(forKey:"previousInput") else {return}
        guard let current=AudioDevices.current else {error=tr("请检查 Mac 声音输入设备。");return}
        if current==AudioDevices.micUID && (!confirmed || locked || asleep) {
            note=tr("已保留手机麦克风。确认 Skydive 结束监听后，可在设置中恢复原输入。")
            return
        }
        if current==AudioDevices.micUID && !AudioDevices.select(old) {
            error=tr("原输入设备不可用，请手动检查 Mac 声音设置。")
            return
        }
        defaults.removeObject(forKey:"previousInput")
        note=""
        refresh()
    }

    func start() {
        guard !started else {return}
        refresh()
        error="";note=""
        guard !asleep else {error=tr("请先唤醒这台 Mac。");return}
        guard readyForScreen else {error=tr("请先允许屏幕录制，并按系统提示重新打开应用。");return}
        guard mode != "mobile" || hasMic else {error=tr("未检测到手机麦克风。请确认已安装 Skydive Mobile Mic，或选择仅测音。");return}
        guard currentScreen=="main" || screens[currentScreen] != nil else {error=tr("所选显示器已断开，请重新选择。");return}
        let process=Process()
        process.executableURL=Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/RelayHost.app/Contents/MacOS/RelayHost")
        let bitrate=width>=2560 ? 20 : width==1280 ? 6 : 12
        sharedDisplay=UInt32(currentScreen) ?? CGMainDisplayID()
        process.arguments=["--"+network,"--display",String(sharedDisplay),"--width",String(width),"--mbps",String(bitrate),"--audio",mode]
        let env=ProcessInfo.processInfo.environment
        process.environment=["HOME":NSHomeDirectory(),"LANG":"en_US.UTF-8","TMPDIR":NSTemporaryDirectory(),
            "PATH":"/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin:/Applications/Tailscale.app/Contents/MacOS",
            "USER":env["USER"] ?? NSUserName()]
        let controls=Pipe(), output=Pipe()
        process.standardInput=controls
        process.standardOutput=output
        process.standardError=FileHandle.nullDevice
        let id=UUID()
        startingID=id
        do {try process.run()} catch {self.error=tr("主机启动失败，请重新安装完整应用。");return}
        try? output.fileHandleForWriting.close()
        try? controls.fileHandleForReading.close()
        child=process
        handle=controls.fileHandleForWriting
        phase = .starting
        statusChanged?("starting")
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            var pending=Data()
            while true {
                let chunk=output.fileHandleForReading.availableData
                if chunk.isEmpty {break}
                pending.append(chunk)
                while let nl=pending.firstIndex(of:10) {
                    let data=Data(pending[..<nl])
                    pending.removeSubrange(...nl)
                    DispatchQueue.main.async {self?.consume(data,id:id)}
                }
            }
            process.waitUntilExit()
            DispatchQueue.main.async {self?.ended(id)}
        }
        Task {
            try? await Task.sleep(nanoseconds:15_000_000_000)
            guard id==startingID && phase == .starting else{return}
            self.error=network=="tailnet" ? tr("主机启动超时。请检查 Tailscale 和 HTTPS 设置。") :
                tr("主机启动超时。请检查本地网络权限和 8443 端口。")
            stop()
        }
    }

    private func consume(_ data: Data,id:UUID) {
        guard id==startingID, phase != .stopping,
              let m=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let event=m["event"] as? String else{return}
        switch event {
        case "ready":
            phase = .waiting
            if allowClicks { send("clicks-on") }
            defaults.set(true,forKey:"resume")
            locked=m["locked"] as? Bool ?? true
            if !locked && mode=="mobile" && switchMic {changeInput()}
            if !locked && launchSky {perform("open")}
        case "status":
            let wasLocked=locked
            locked=m["locked"] as? Bool ?? true
            if locked {pairLink=""}
            if wasLocked && !locked && mode=="mobile" && switchMic {changeInput()}
            active=m["active"] as? String ?? ""
            devices=m["devices"] as? [String] ?? []
            speaking=m["speaking"] as? Bool ?? false
            streaming=m["streaming"] as? Bool ?? false
            if let problem=m["error"] as? String,!problem.isEmpty {error=tr(problem)}
            else if streaming && error.hasPrefix(tr("手机连接超时")) {error=""}
            phase=active.isEmpty ? .waiting : .connected
            if !active.isEmpty {pairLink=""}
            statusChanged?(speaking ? "talk" : active.isEmpty ? "waiting":"connected")
        case "pair":
            guard phase == .waiting && !locked else {return}
            pairLink=m["link"] as? String ?? ""
            expires=Date().addingTimeInterval(300)
        case "expired": pairLink=""
        case "failure": error=tr(m["error"] as? String ?? "启动失败。")
        case "click":
            guard allowClicks, online, streaming, !active.isEmpty, !locked, !asleep,
                  m["device"] as? String == active,
                  let sent=m["timestamp"] as? Double,
                  (0...0.35).contains(Date().timeIntervalSince1970-sent),
                  let x=m["x"] as? Double, let y=m["y"] as? Double else {return}
            if !DesktopClick.send(on:sharedDisplay,x:x,y:y) {
                error=tr("无法点击桌面，请检查显示器和辅助功能授权。")
            }
        case "skydive":
            guard let action=m["action"] as? String,let request=m["request"] as? String else{return}
            perform(action,request:request)
        default: break
        }
    }

    func perform(_ action:String, request:String?=nil) {
        let id=startingID,device=active
        func respond(_ result:(Bool,String)) {
            note=tr(result.1)
            if let request,startingID==id,active==device,
               let bytes=try? JSONSerialization.data(withJSONObject:["request":request,"ok":result.0,"message":result.1]),
               let line=String(data:bytes,encoding:.utf8) {send(line)}
        }
        guard !locked && !asleep else {respond((false,"Mac 已锁定，请先完成系统登录。"));return}
        if request != nil {
            guard allowActions else {respond((false,"请在 Mac 主机「设置」允许手机使用 Skydive 快捷键。"));return}
            guard online,streaming,!active.isEmpty else {respond((false,"等待手机出现 Mac 画面后再试。"));return}
        }
        guard !commandBusy else {respond((false,"正在打开 Skydive，请稍候。"));return}
        if let shortcut=VoiceShortcut(action:action) {
            // Always allow the user to stop even after the input or audio mode changes.
            if shortcut == .listen {
                guard mode=="mobile" else {
                    respond((false,"在 Mac 停止主机，选择「手机麦克风」后再启动主机。"));return
                }
                guard AudioDevices.current==AudioDevices.micUID else {
                    respond((false,"在 Mac 主机点「将 Mac 声音输入切换到手机」。"));return
                }
            }
            respond(Sky.sendVoiceShortcut(shortcut))
            return
        }
        guard action=="open" else {respond((false,"请更新手机和 Mac 上的 Skydive Mobile。"));return}
        commandBusy=true
        Task {
            defer {commandBusy=false}
            if locked || asleep {return}
            if request != nil && (startingID != id || !online || active != device || !allowActions) {return}
            respond(await Sky.launch())
        }
    }

    func send(_ command:String) {
        guard let handle else{return}
        do {try handle.write(contentsOf: Data((command+"\n").utf8))}
        catch {self.error=tr("主机已断开。")}
    }
    func hideCode() {
        pairLink=""
        send("cancel")
    }
    func stop(explicit:Bool=true,restoreAudio:Bool=false) {
        if explicit {defaults.set(false,forKey:"resume");wasRunning=false}
        guard let child,phase != .stopping else {return}
        restoreAfterStop=explicit && restoreAudio && !locked && !asleep
        phase = .stopping
        pairLink=""
        send("stop")
        try? handle?.close()
        handle=nil
        let id=startingID
        Task {
            try? await Task.sleep(nanoseconds:3_000_000_000)
            if id==startingID && child.isRunning {child.terminate()}
        }
    }
    private func ended(_ id:UUID) {
        guard startingID==id else{return}
        if phase != .stopping && error.isEmpty { error=tr("主机已退出，请检查连接或重新启动。") }
        try? handle?.close()
        child=nil; handle=nil
        phase = .stopped;active="";streaming=false;speaking=false;pairLink=""
        statusChanged?("off")
        if !wasRunning {restoreInput(confirmed:restoreAfterStop)}
        restoreAfterStop=false
        if let onStopped {onStopped()} else {resumeIfNeeded()}
    }

    func privacy(_ anchor:String) {
        if anchor=="ScreenCapture" && !readyForScreen {awaitingPermission?(.screen)}
        if anchor=="Accessibility" && !access {awaitingPermission?(.accessibility)}
        if anchor=="LocalNetwork" {awaitingPermission?(.localNetwork)}
        openSettings("com.apple.preference.security?Privacy_"+anchor,path:tr("隐私与安全性"))
    }
    func askScreen() {
        guard !readyForScreen else {return}
        awaitingPermission?(.screen)
        if !CGRequestScreenCaptureAccess() {
            openSettings("com.apple.preference.security?Privacy_ScreenCapture",path:tr("隐私与安全性 → 屏幕与系统音频录制"))
        }
        refresh()
    }
}
