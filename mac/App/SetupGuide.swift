import SwiftUI

struct SetupGuide: View {
    @ObservedObject var model: HostModel
    @Binding var step: Int
    let leave: (Int) -> Void
    let stop: () -> Void
    private let titles = [tr("让手机看到 Mac"), tr("选择连接方式"), tr("把两台设备连起来"), tr("试试手机麦克风"), tr("和 Skydive 说话"), tr("按需开启更多功能")]
    private let icons = ["rectangle.on.rectangle", "wifi", "qrcode.viewfinder", "waveform", "mic", "cursorarrow.click"]
    private let accent = Color(red: 0.51, green: 0.95, blue: 0.78)
    private var index: Int { min(max(0, step), titles.count - 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(tr("新手引导")+"   \(index+1) / \(titles.count)").foregroundStyle(accent)
                Spacer()
                Button(tr("返回主机")) { leave(0) }.buttonStyle(.plain)
            }
            ProgressView(value: Double(index+1), total: Double(titles.count))
            Label(titles[index], systemImage: icons[index]).font(.title2.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch index {
                    case 0: permissions
                    case 1: network
                    case 2: pairing
                    case 3: microphone
                    case 4: skydive
                    default: extra
                    }
                    if !model.error.isEmpty { Text(tr(model.error)).foregroundStyle(.orange) }
                    if !model.note.isEmpty { Text(tr(model.note)).foregroundStyle(accent) }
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
            Text(tr("先在 Mac 上允许录屏，再用手机扫码。只看画面，完成前三步就可以开始。"))
            status(model.readyForScreen ? tr("屏幕录制已允许") : tr("等待录屏授权"), model.readyForScreen)
            Text(tr("在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」打开 Skydive Mobile。若系统提示「退出并重新打开」，只需重开 App。授权后会回到这一步。"))
            HStack {
                Button(model.readyForScreen ? tr("打开录屏设置") : tr("允许屏幕录制")) {
                    if model.readyForScreen { model.privacy("ScreenCapture") } else { model.askScreen() }
                }.buttonStyle(ActionStyle())
                Button(tr("重新检查")) { model.refresh() }.buttonStyle(ActionStyle())
            }
            Divider()
            Label(tr("在哪里找到主机？"), systemImage:"menubar.rectangle").font(.headline)
            Text(tr("关闭窗口后，点 Mac 屏幕右上角的双箭头图标就能回来。绿点表示共享画面，橙点表示接收语音。"))
        }
    }

    private var network: some View {
        Group {
            Picker(tr("连接方式"),selection:$model.network) {
                Text(tr("同一网络")).tag("lan")
                Text(tr("外出 · Tailscale")).tag("tailnet")
            }.pickerStyle(.segmented).labelsHidden().disabled(model.started)
            if model.network=="lan" {
                Text(tr("手机连上 Mac 所在的 Wi-Fi。系统询问时点「允许」访问本地网络。两台设备都在家时，选这个最简单。"))
                Button(tr("打开本地网络权限")) { model.privacy("LocalNetwork") }.buttonStyle(ActionStyle())
            } else {
                Text(tr("在 Mac 和手机安装 Tailscale，用同一个账号登录并连接。打开 DNS 控制台，依次开启 MagicDNS 和 HTTPS Certificates。"))
                HStack {
                    Link(tr("下载 Tailscale ↗"),destination:URL(string:"https://tailscale.com/download")!)
                    Spacer()
                    Link(tr("打开 DNS 控制台 ↗"),destination:URL(string:"https://login.tailscale.com/admin/dns")!)
                }
                Text(tr("在 Mac 菜单栏打开 Tailscale，确认已连接并已安装命令行工具。"))
            }
            Divider()
            Picker(tr("共享屏幕"),selection:$model.currentScreen) {
                Text(tr("主显示器")).tag("main")
                ForEach(model.screens.keys.sorted(),id:\.self) { id in Text(model.screens[id] ?? id).tag(id) }
            }.disabled(model.started)
            if model.started {
                Button(tr("停止主机后更改")) { stop() }.buttonStyle(ActionStyle())
            } else { Text(tr("选好要看的屏幕。换连接方式后，请在下一步重新扫码。")).foregroundStyle(.secondary) }
        }
    }

    private var pairing: some View {
        Group {
            status(tr("主机已启动"),model.online)
            if !model.readyForScreen {
                Button(tr("返回录屏授权")) { step=0 }.buttonStyle(ActionStyle())
            } else if !model.online {
                Text(tr("第一次建议用「仅测音」。手机看到 Mac 后，按住测音就能检查音量。"))
                Picker(tr("手机声音"),selection:$model.mode) {
                    Text(tr("仅测音")).tag("meter")
                    Text(tr("手机麦克风")).tag("mobile")
                    Text(tr("关闭音频")).tag("off")
                }.disabled(model.started)
                Button(model.started ? tr("正在切换…") : tr("启动主机")) { model.start() }.buttonStyle(ActionStyle()).disabled(model.started)
            } else if model.locked { Text(tr("解锁这台 Mac 后继续。")) }
            else if model.active.isEmpty {
                Button(tr("添加手机 · 显示配对码")) { model.send("pair") }.buttonStyle(ActionStyle())
            } else if !model.streaming {
                Text(tr("手机正在连接，等待第一帧画面…")).foregroundStyle(.secondary)
            }
            status(model.streaming ? tr("正在共享画面") : tr("等待手机连接"), model.streaming)
            Text(tr("用手机打开 Skydive Mobile，扫 Mac 上的二维码。也可以点「从相册识别」选一张配对码截图。每个码可用一次，5 分钟内有效。"))
            Text(tr("配对过的手机直接点「连接 Mac」。换手机时，先断开正在观看的那一台。")).foregroundStyle(.secondary)
        }
    }

    private var microphone: some View {
        Group {
            Text(tr("竖起手机，点「按住测音」。授权后再按住说句话，看到音量变化就可以切换输入。"))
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
            Text(tr("先在 Mac 登录 ChatGPT，打开 Skydive，按提示完成它的授权。确认 Skydive 的输入也选了 Skydive Mobile Mic。"))
            status(model.access ? tr("辅助功能已允许") : tr("在「辅助功能」打开 Skydive Mobile"),model.access)
            HStack {
                Button(tr("打开辅助功能")) { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
                Button(tr("重新检查")) { model.refresh() }.buttonStyle(ActionStyle())
                Button(tr("打开 Skydive")) { model.perform("open") }.buttonStyle(ActionStyle())
            }
            Toggle(tr("允许已配对手机打开 Skydive 和发送语音快捷键"),isOn:$model.allowActions)
            Text(tr("核对 Mac 快捷键。手机「开始监听」发送 ⌥ 空格，「结束监听」发送 ⇧⌘.。确认正在监听后再按住说话，松手停止送音。"))
            Text(tr("结束时点「Skydive → 结束监听」，确认 Mac 停止监听后再停主机。")).foregroundStyle(accent)
        }
    }

    private var extra: some View {
        Group {
            Toggle(tr("允许已配对手机点击共享屏幕"),isOn:$model.allowClicks)
            Text(tr("允许辅助功能后，手机点「操控」，单击画面即可操作。点「退出操控」回到观看。双击放大，拖动画面，点「全景」还原。"))
            Button(tr("打开辅助功能")) { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
            Divider()
            Text(tr("在外面登录锁屏的 Mac？先选择 Tailscale 配对，再到「远程登录」为自己的账户打开屏幕共享。"))
            Button(tr("设置远程登录")) { leave(3) }.buttonStyle(ActionStyle())
            Text(tr("在「设置」还能打开登录时启动、自动切换声音输入，或调整画质。"))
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
            model.note=model.hasMic ? tr("Skydive Mobile Mic 已就绪。") : tr("请在「声音设置 → 输入」检查 Skydive Mobile Mic，随后点「重新检查」。")
        }
    }
}
