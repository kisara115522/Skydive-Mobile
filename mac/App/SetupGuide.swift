import SwiftUI

struct SetupGuide: View {
    @ObservedObject var model: HostModel
    @Binding var step: Int
    let leave: (Int) -> Void
    let stop: () -> Void
    private let titles = ["让手机看到 Mac", "选择连接方式", "把两台设备连起来", "试试手机麦克风", "和 Skydive 说话", "按需开启更多功能"]
    private let icons = ["rectangle.on.rectangle", "wifi", "qrcode.viewfinder", "waveform", "mic", "cursorarrow.click"]
    private let accent = Color(red: 0.51, green: 0.95, blue: 0.78)
    private var index: Int { min(max(0, step), titles.count - 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("新手引导   \(index+1) / \(titles.count)").foregroundStyle(accent)
                Spacer()
                Button("返回主机") { leave(0) }.buttonStyle(.plain)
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
                    if !model.error.isEmpty { Text(model.error).foregroundStyle(.orange) }
                    if !model.note.isEmpty { Text(model.note).foregroundStyle(accent) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                 .font(.system(size: 14)).lineSpacing(3).padding(.bottom, 4)
            }.id(index)
            HStack {
                Button("上一步") { step=index-1 }.buttonStyle(ActionStyle()).disabled(index==0)
                Button(index==titles.count-1 ? "完成设置" : "下一步") {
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
            Text("先在 Mac 上允许录屏，再用手机扫码。只看画面，完成前三步就可以开始。")
            status(model.readyForScreen ? "屏幕录制已允许" : "等待录屏授权", model.readyForScreen)
            Text("在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」打开 Skydive Mobile。若系统提示「退出并重新打开」，只需重开 App。授权后会回到这一步。")
            HStack {
                Button(model.readyForScreen ? "打开录屏设置" : "允许屏幕录制") {
                    if model.readyForScreen { model.privacy("ScreenCapture") } else { model.askScreen() }
                }.buttonStyle(ActionStyle())
                Button("重新检查") { model.refresh() }.buttonStyle(ActionStyle())
            }
            Divider()
            Label("在哪里找到主机？", systemImage:"menubar.rectangle").font(.headline)
            Text("关闭窗口后，点 Mac 屏幕右上角的双箭头图标就能回来。绿点表示共享画面，橙点表示接收语音。")
        }
    }

    private var network: some View {
        Group {
            Picker("连接方式",selection:$model.network) {
                Text("同一网络").tag("lan")
                Text("外出 · Tailscale").tag("tailnet")
            }.pickerStyle(.segmented).labelsHidden().disabled(model.started)
            if model.network=="lan" {
                Text("手机连上 Mac 所在的 Wi-Fi。系统询问时点「允许」访问本地网络。两台设备都在家时，选这个最简单。")
                Button("打开本地网络权限") { model.privacy("LocalNetwork") }.buttonStyle(ActionStyle())
            } else {
                Text("在 Mac 和手机安装 Tailscale，用同一个账号登录并连接。打开 DNS 控制台，依次开启 MagicDNS 和 HTTPS Certificates。")
                HStack {
                    Link("下载 Tailscale ↗",destination:URL(string:"https://tailscale.com/download")!)
                    Spacer()
                    Link("打开 DNS 控制台 ↗",destination:URL(string:"https://login.tailscale.com/admin/dns")!)
                }
                Text("在 Mac 菜单栏打开 Tailscale，确认已连接并已安装命令行工具。")
            }
            Divider()
            Picker("共享屏幕",selection:$model.currentScreen) {
                Text("主显示器").tag("main")
                ForEach(model.screens.keys.sorted(),id:\.self) { id in Text(model.screens[id] ?? id).tag(id) }
            }.disabled(model.started)
            if model.started {
                Button("停止主机后更改") { stop() }.buttonStyle(ActionStyle())
            } else { Text("选好要看的屏幕。换连接方式后，请在下一步重新扫码。").foregroundStyle(.secondary) }
        }
    }

    private var pairing: some View {
        Group {
            status("主机已启动",model.online)
            if !model.readyForScreen {
                Button("返回录屏授权") { step=0 }.buttonStyle(ActionStyle())
            } else if !model.online {
                Text("第一次建议用「仅测音」。手机看到 Mac 后，按住测音就能检查音量。")
                Picker("手机声音",selection:$model.mode) {
                    Text("仅测音").tag("meter")
                    Text("手机麦克风").tag("mobile")
                    Text("关闭").tag("off")
                }.disabled(model.started)
                Button(model.started ? "正在切换…" : "启动主机") { model.start() }.buttonStyle(ActionStyle()).disabled(model.started)
            } else if model.locked { Text("解锁这台 Mac 后继续。") }
            else if model.active.isEmpty {
                Button("添加手机 · 显示配对码") { model.send("pair") }.buttonStyle(ActionStyle())
            } else if !model.streaming {
                Text("手机正在连接，等待第一帧画面…").foregroundStyle(.secondary)
            }
            status(model.streaming ? "正在共享画面" : "等待手机连接", model.streaming)
            Text("用手机打开 Skydive Mobile，扫 Mac 上的二维码。也可以点「从相册识别」选一张配对码截图。每个码可用一次，5 分钟内有效。")
            Text("配对过的手机直接点「连接 Mac」。换手机时，先断开正在观看的那一台。").foregroundStyle(.secondary)
        }
    }

    private var microphone: some View {
        Group {
            Text("竖起手机，点「按住测音」。授权后再按住说句话，看到音量变化就可以切换输入。")
            status(model.hasMic ? "已安装 Skydive Mobile Mic" : "等待识别 Skydive Mobile Mic",model.hasMic)
            if !model.hasMic {DriverHelp(model:model)}
            status("主机使用「手机麦克风」",model.online && model.mode=="mobile")
            if model.started && model.mode != "mobile" {
                Button("停止主机，准备切换") { stop() }.buttonStyle(ActionStyle()).disabled(!model.online)
            } else if !model.started {
                Button("使用手机麦克风启动主机") { model.mode="mobile"; model.start() }
                    .buttonStyle(ActionStyle()).disabled(!model.hasMic || !model.readyForScreen)
            }
            status("Mac 输入为 Skydive Mobile Mic",model.usingMic)
            HStack {
                if !model.usingMic {
                    Button("切换 Mac 输入") { model.changeInput() }.buttonStyle(ActionStyle())
                        .disabled(!model.hasMic || !model.online || model.mode != "mobile")
                }
                Button("打开声音设置") { model.openSettings("com.apple.Sound-Settings.extension",path:"声音 → 输入") }.buttonStyle(ActionStyle())
                Button("重新检查") { model.refresh() }.buttonStyle(ActionStyle())
            }
            Text("输出保留扬声器或耳机。切换输入也会影响其他录音软件。主机重启后，手机点「连接 Mac」。").foregroundStyle(.secondary)
        }
    }

    private var skydive: some View {
        Group {
            Text("先在 Mac 登录 ChatGPT，打开 Skydive，按提示完成它的授权。确认 Skydive 的输入也选了 Skydive Mobile Mic。")
            status(model.access ? "辅助功能已允许" : "在「辅助功能」打开 Skydive Mobile",model.access)
            HStack {
                Button("打开辅助功能") { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
                Button("重新检查") { model.refresh() }.buttonStyle(ActionStyle())
                Button("打开 Skydive") { model.perform("open") }.buttonStyle(ActionStyle())
            }
            Toggle("允许已配对手机打开 Skydive 和发送语音快捷键",isOn:$model.allowActions)
            Text("核对 Mac 快捷键。手机「开始监听」发送 ⌥ 空格，「结束监听」发送 ⇧⌘.。确认正在监听后再按住说话，松手停止送音。")
            Text("结束时点「Skydive → 结束监听」，确认 Mac 停止监听后再停主机。").foregroundStyle(accent)
        }
    }

    private var extra: some View {
        Group {
            Toggle("允许已配对手机点击共享屏幕",isOn:$model.allowClicks)
            Text("允许辅助功能后，手机点「操控」，单击画面即可操作。点「退出操控」回到观看。双击放大，拖动画面，点「全景」还原。")
            Button("打开辅助功能") { model.privacy("Accessibility") }.buttonStyle(ActionStyle())
            Divider()
            Text("在外面登录锁屏的 Mac？先选择 Tailscale 配对，再到「远程登录」为自己的账户打开屏幕共享。")
            Button("设置远程登录") { leave(3) }.buttonStyle(ActionStyle())
            Text("在「设置」还能打开登录时启动、自动切换声音输入，或调整画质。")
            Button("打开主机设置") { leave(2) }.buttonStyle(ActionStyle())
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
            Button(refreshing ? "正在检测麦克风…" : "刷新音频服务") {
                model.refresh()
                if !model.hasMic {confirming=true}
            }.disabled(model.started || refreshing)
            .alert("刷新 Mac 音频服务？",isPresented:$confirming) {
                Button("取消",role:.cancel){}
                Button("刷新"){refreshAudio()}
            } message:{Text("所有应用的音频会短暂中断。请先结束监听和通话，再确认管理员授权。")}
        } else {
            Text("打开 Mac 安装包，在「自定」中勾选 Skydive Mobile Mic，安装后点击「重新检查」。")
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
            model.note=model.hasMic ? "Skydive Mobile Mic 已就绪。" : "请在「声音设置 → 输入」检查 Skydive Mobile Mic，随后点「重新检查」。"
        }
    }
}
