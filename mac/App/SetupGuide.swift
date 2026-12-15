import SwiftUI

struct SetupGuide: View {
    @ObservedObject var model: HostModel
    @Binding var step: Int
    let leave: (Int) -> Void
    let stop: () -> Void
    private let titles = [tr("屏幕录制权限"), tr("选择连接方式"), tr("连接与配对"), tr("麦克风与语音"), tr("Skydive 语音控制"), tr("桌面操控与远程登录")]
    private let icons = ["rectangle.on.rectangle", "wifi", "qrcode.viewfinder", "waveform", "mic", "cursorarrow.click"]
    private let accent = Color(red: 0.51, green: 0.95, blue: 0.78)
    private var index: Int { min(max(0, step), titles.count - 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Menu {
                    ForEach(titles.indices,id:\.self) { n in
                        Button(String(n+1)+"   "+titles[n]){step=n}
                    }
                } label: {
                    Label(tr("新手引导")+"   \(index+1) / \(titles.count)",systemImage:"list.bullet")
                }.menuStyle(.borderlessButton).fixedSize().foregroundStyle(accent)
                Spacer()
                Button(tr("返回主机")) { leave(0) }.buttonStyle(.plain)
            }
            ProgressView(value: Double(index+1), total: Double(titles.count))
            Label(titles[index], systemImage: icons[index]).font(.title2.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if model.hasNetworkIssue {
                        if index==1 {
                            GuideIssue(model:model,message:model.error,action:model.networkAction).foregroundStyle(.orange)
                        } else {
                            NetworkRecovery(model:model) { step=1 }
                        }
                    }
                    switch index {
                    case 0: permissions
                    case 1: network
                    case 2: pairing
                    case 3: microphone
                    case 4: skydive
                    default: extra
                    }
                    if !model.error.isEmpty && !model.hasNetworkIssue { GuideIssue(model:model,message:model.error).foregroundStyle(.orange) }
                    if !model.note.isEmpty { GuideFeedback(model:model).foregroundStyle(accent) }
                    Text(tr("权限与常见问题")).font(.headline)
                    GuideHelp(model:model,keys:[
                        ["screen","install"], ["local","tailscale","dns","direct"],
                        ["firewall","port","pair","offline"], ["sound","driver"],
                        ["access","chatgpt"], ["mouse","video","sharing","login"]
                    ][index])
                }.frame(maxWidth: .infinity, alignment: .leading)
                 .font(.system(size: 14)).lineSpacing(3).padding(.bottom, 4)
            }.id(index)
            HStack {
                Button(tr("上一步")) { step=index-1 }.buttonStyle(ActionStyle()).disabled(index==0)
                Button(index==titles.count-1 ? tr("完成设置") : tr("下一步")) {
                    if index==titles.count-1 { step=0; leave(0) }
                    else { step=index+1 }
                }.buttonStyle(ActionStyle(primary:true))
            }
        }
        .onAppear { UserDefaults.standard.set(true, forKey:"setupOpen") }
        .onChange(of:model.streaming) { _, streaming in
            if streaming && index==2 { step=3 }
        }
    }

    private func status(_ text:String,_ ready:Bool) -> some View {
        Label(text, systemImage:ready ? "checkmark.circle.fill":"circle")
            .foregroundStyle(ready ? accent:Color.secondary)
    }

    private var permissions: some View {
        Group {
            Text(tr("屏幕录制权限用于向已配对的手机共享所选显示器。完成前三步即可查看桌面。"))
            status(model.readyForScreen ? tr("屏幕录制已允许") : tr("等待录屏授权"), model.readyForScreen)
            Text(tr("在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」打开 Skydive Mobile。若系统提示「退出并重新打开」，只需重开 App。授权后会回到这一步。"))
            HStack {
                Button(model.readyForScreen ? tr("打开录屏设置") : tr("允许屏幕录制")) {
                    if model.readyForScreen { model.privacy("ScreenCapture") } else { model.askScreen() }
                }.buttonStyle(ActionStyle())
                Button(tr("重新检查")) { model.refresh() }.buttonStyle(ActionStyle())
            }
            Divider()
            Label(tr("主机面板入口"), systemImage:"menubar.rectangle").font(.headline)
            Text(tr("点击菜单栏双箭头可重新打开主机面板。绿色表示正在共享画面，橙色表示正在接收语音。"))
        }
    }

    private var network: some View {
        Group {
            NetworkPicker(model:model)
            if model.network=="lan" {
                Text(tr("请将手机和 Mac 接入同一 Wi-Fi。本地网络权限用于两端直接通信。收到系统提示时，选择「允许」。"))
                Button(tr("打开本地网络权限")) { model.privacy("LocalNetwork") }.buttonStyle(ActionStyle())
            } else if model.network=="headscale" {
                Text(tr("适用于官方 Tailscale 和自建 Headscale，无需 MagicDNS 或 Serve。用同一账号将两端连入同一私网，确认都显示 Connected。"))
                DirectAddress(model:model)
                Text(tr("默认自动识别地址。手动填写时，请从 Mac 菜单栏的 Tailscale 复制本机的 100.x 地址。不要填服务器域名或手机地址。"))
                Text(tr("更新两端应用，允许手机访问 Mac 的 TCP 8443 端口，点下一步启动主机并重新扫码。直连支持桌面、操控和语音，请先在 Mac 上解锁。"))
            } else {
                TailscaleGuide()
            }
            Divider()
            Picker(tr("共享屏幕"),selection:$model.currentScreen) {
                Text(tr("主显示器")).tag("main")
                ForEach(model.screens.keys.sorted(),id:\.self) { id in Text(model.screens[id] ?? id).tag(id) }
            }.disabled(model.started)
            if model.started {
                Button(tr("停止主机后更改")) { stop() }.buttonStyle(ActionStyle())
            } else { Text(tr("请选择共享显示器。切换连接方式后，请重新扫码配对。")).foregroundStyle(.secondary) }
        }
    }

    private var pairing: some View {
        Group {
            status(tr("主机已启动"),model.online)
            if !model.readyForScreen {
                Button(tr("返回录屏授权")) { step=0 }.buttonStyle(ActionStyle())
            } else if !model.online {
                if model.network != "tailnet" {FirewallTip(model:model)}
                Text(tr("首次连接建议选择「仅测音」。连接成功后，按住手机上的测音按钮检查输入电平。"))
                Picker(tr("手机声音"),selection:$model.mode) {
                    Text(tr("仅测音")).tag("meter")
                    Text(tr("手机麦克风")).tag("mobile")
                    Text(tr("关闭音频")).tag("off")
                }.disabled(model.started)
                if !model.hasNetworkIssue {
                    Button(model.started ? tr("正在切换…") : tr("启动主机")) { model.start() }.buttonStyle(ActionStyle()).disabled(model.started)
                }
            } else if model.locked { Text(tr("解锁这台 Mac 后继续。")) }
            else if model.active.isEmpty {
                Button(tr("添加手机 · 显示配对码")) { model.send("pair") }.buttonStyle(ActionStyle())
            } else if !model.streaming {
                Text(tr("手机正在连接，等待第一帧画面…")).foregroundStyle(.secondary)
            }
            status(model.streaming ? tr("正在共享画面") : tr("等待手机连接"), model.streaming)
            Text(tr("用手机打开 Skydive Mobile，扫 Mac 上的二维码。也可以点「从相册识别」选一张配对码截图。每个码可用一次，5 分钟内有效。"))
            Text(tr("已配对设备可选择「连接 Mac」。切换手机前，请断开当前设备。")).foregroundStyle(.secondary)
        }
    }

    private var microphone: some View {
        Group {
            Text(tr("在手机上选择「按住测音」并允许麦克风访问。再次按住按钮进行语音测试，确认电平随声音变化。"))
            status(model.hasMic ? tr("已安装 Skydive Mobile Mic") : tr("等待识别 Skydive Mobile Mic"),model.hasMic)
            if !model.hasMic {DriverHelp(model:model)}
            status(tr("主机使用「手机麦克风」"),model.online && model.mode=="mobile")
            if model.started && model.mode != "mobile" {
                Button(tr("停止主机，准备切换")) { stop() }.buttonStyle(ActionStyle()).disabled(!model.online)
            } else if !model.started {
                Button(tr("使用手机麦克风启动主机")) { model.mode="mobile"; model.start() }
                    .buttonStyle(ActionStyle()).disabled(!model.hasMic || !model.readyForScreen)
            }
            status(tr("Mac 输入为 Skydive Mobile Mic"),model.usingMic)
            HStack {
                if !model.usingMic {
                    Button(tr("切换 Mac 输入")) { model.changeInput() }.buttonStyle(ActionStyle())
                        .disabled(!model.hasMic || !model.online || model.mode != "mobile")
                }
                Button(tr("打开声音设置")) { model.openSettings("com.apple.Sound-Settings.extension",path:tr("声音 → 输入")) }.buttonStyle(ActionStyle())
                Button(tr("重新检查")) { model.refresh() }.buttonStyle(ActionStyle())
            }
            Text(tr("输出保留扬声器或耳机。切换输入也会影响其他录音软件。主机重启后，手机点「连接 Mac」。")).foregroundStyle(.secondary)
        }
    }

    private var skydive: some View {
        Group {
            Text(tr("在 Mac 登录 ChatGPT，打开 Skydive，选择 Skydive Mobile Mic 作为输入。"))
            Text(tr("辅助功能用于从手机发送语音快捷键和鼠标操作。只看桌面可以跳过。"))
            status(model.access ? tr("辅助功能已允许") : tr("在「辅助功能」打开 Skydive Mobile"),model.access)
            HStack {
                Button(tr("打开辅助功能")) { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
                Button(tr("重新检查")) { model.refresh() }.buttonStyle(ActionStyle())
                Button(tr("打开 Skydive")) { model.perform("open") }.buttonStyle(ActionStyle())
            }
            Toggle(tr("允许已配对手机打开 Skydive 和发送语音快捷键"),isOn:$model.allowActions)
            Text(tr("「开始监听」发送 ⌥ 空格，「结束监听」发送 ⇧⌘.。按键模式下松开即静音。实时模式下轻触底部按钮开启麦克风，再次轻触静音。"))
            Text(tr("结束时点「Skydive → 结束监听」，确认 Mac 停止监听后再停主机。")).foregroundStyle(accent)
        }
    }

    private var extra: some View {
        Group {
            Toggle(tr("允许已配对手机操控鼠标"),isOn:$model.allowClicks)
            Text(tr("允许辅助功能后，在手机点「操控」。单指滑动移动鼠标，轻点在指针处单击，长按后滑动拖拽。双指平移或缩放。"))
            Button(tr("打开辅助功能")) { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
            Divider()
            Text(tr("屏幕共享用于远程登录锁定的 Mac。选择 Tailscale 域名模式配对后，仅对自己的账户开启。IP 直连和同一网络模式下，请先在 Mac 本机解锁。"))
            Button(tr("设置远程登录")) { leave(3) }.buttonStyle(ActionStyle())
            Text(tr("登录时启动可在进入 Mac 账户后打开主机。自动切换输入会影响使用系统麦克风的其他应用。两项都可在「设置」关闭。"))
            Button(tr("打开主机设置")) { leave(2) }.buttonStyle(ActionStyle())
        }
    }
}

struct DriverHelp: View {
    @ObservedObject var model: HostModel
    @State private var confirming=false
    @State private var refreshing=false
    private var installed:Bool {
        FileManager.default.fileExists(atPath:"/Library/Audio/Plug-Ins/HAL/SkydiveMobileMic.driver/Contents/MacOS/SkydiveMic")
    }
    var body:some View {
        if installed {
            Button(refreshing ? tr("正在检测麦克风…") : tr("刷新音频服务")) {
                model.refresh()
                if !model.hasMic {confirming=true}
            }.disabled(model.started || refreshing)
            .alert(tr("刷新 Mac 音频服务？"),isPresented:$confirming) {
                Button(tr("取消"),role:.cancel){}
                Button(tr("刷新")){refreshAudio()}
            } message:{Text(tr("所有应用的音频会短暂中断。请先结束监听和通话，再确认管理员授权。"))}
        } else {
            Text(tr("打开 Mac 安装包，在「自定」中勾选 Skydive Mobile Mic，安装后点击「重新检查」。"))
        }
    }
    private func refreshAudio() {
        guard installed, !model.started, !model.hasMic, !refreshing else {return}
        refreshing=true
        Task {
            defer {refreshing=false}
            let ok=await Task.detached {
                let p=Process()
                p.executableURL=URL(fileURLWithPath:"/usr/bin/osascript")
                p.arguments=["-e",#"do shell script "/bin/launchctl kickstart -k system/com.apple.audio.coreaudiod" with administrator privileges"#]
                p.standardError=FileHandle.nullDevice
                p.standardOutput=FileHandle.nullDevice
                do {try p.run();p.waitUntilExit();return p.terminationStatus==0} catch {return false}
            }.value
            if ok {
                for _ in 0..<10 {
                    try? await Task.sleep(nanoseconds:500_000_000)
                    if AudioDevices.lookup(AudioDevices.micUID) != nil {break}
                }
            }
            model.refresh()
            model.actionFailed = !model.hasMic
            model.note=model.hasMic ? tr("Skydive Mobile Mic 已就绪。") : tr("请在「声音设置 → 输入」检查 Skydive Mobile Mic，随后点「重新检查」。")
        }
    }
}
