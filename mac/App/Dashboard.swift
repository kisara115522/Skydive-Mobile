import SwiftUI
import CoreImage.CIFilterBuiltins
import ServiceManagement

private let mint=Color(red:0.51,green:0.95,blue:0.78)
private let coral=Color(red:1,green:0.64,blue:0.55)
private let card=Color.white.opacity(0.055)
private let secondary=Color(red:0.66,green:0.72,blue:0.74)

struct ActionStyle:ButtonStyle {
    var primary=false
    var destructive=false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.semibold)).frame(maxWidth:.infinity)
            .frame(height:41).foregroundStyle(primary ? Color.black : destructive ? coral : Color.white)
            .background(primary ? mint : destructive ? coral.opacity(0.13) : Color.white.opacity(0.09),
                        in: RoundedRectangle(cornerRadius:12))
            .opacity(!enabled ? 0.42 : configuration.isPressed ? 0.65 : 1)
    }
}

struct Dashboard:View {
    @ObservedObject var model: HostModel
    @State private var page:Int
    @AppStorage("setupStep") private var setupStep=0
    @State private var revoke:String?
    @State private var copied=false
    @State private var confirmStop=false
    @State private var confirmInput=false
    init(model:HostModel, page:Int?=nil) {
        self.model=model
        let defaults=UserDefaults.standard
        let first=defaults.object(forKey:"resume")==nil && !defaults.bool(forKey:"setupSeen")
        _page=State(initialValue:page ?? PermissionReturn.pending()?.page ?? (first || defaults.bool(forKey:"setupOpen") ? 4:0))
    }
    private var status:String {
        switch model.phase {
        case .stopped:return tr("未启动")
        case .starting:return tr("正在启动")
        case .waiting:return model.locked ? tr("Mac 已锁定"):tr("等待手机连接")
        case .connected:return model.speaking ? tr("正在接收语音"):model.streaming ? tr("正在共享屏幕"):tr("正在连接")
        case .stopping:return tr("正在停止")
        }
    }

    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:9) {
                Image(systemName:"chevron.down.2").font(.system(size:20,weight:.black)).foregroundStyle(mint)
                Text("Skydive Mobile").font(.system(size:20,weight:.bold))
                Spacer()
                Menu {
                    Picker(tr("语言"),selection:$model.language){
                        Text(tr("跟随系统")).tag("system")
                        Text("简体中文").tag("zh")
                        Text("English").tag("en")
                    }
                } label:{
                    Image(systemName:"globe").accessibilityLabel(tr("语言"))
                }.menuStyle(.borderlessButton).fixedSize().help(tr("选择语言"))
                Circle().fill(model.speaking ? coral : model.online ? mint : secondary).frame(width:7,height:7)
                Text(status).foregroundStyle(secondary).font(.system(size:13,weight:.medium))
            }
            if !model.pairLink.isEmpty {
                pairing
            } else if page==4 {
                SetupGuide(model:model,step:$setupStep,leave:{destination in
                    UserDefaults.standard.set(true,forKey:"setupSeen")
                    UserDefaults.standard.set(false,forKey:"setupOpen")
                    page=destination
                },stop:{
                    if model.usingMic && model.savedInput {confirmStop=true} else {model.stop()}
                })
            } else {
                Picker("",selection:$page) {
                    Text(tr("主机")).tag(0)
                    Text(tr("手机")+" · \(model.devices.count)").tag(1)
                    Text(tr("远程登录")).tag(3)
                    Text(tr("设置")).tag(2)
                }.pickerStyle(.segmented).labelsHidden()
                ScrollView(showsIndicators:false) {
                    VStack(alignment:.leading,spacing:15) {
                        if page==0 { home }
                        if page==1 { devices }
                        if page==2 { settings }
                        if page==3 { remoteLogin }
                        if !model.error.isEmpty && !(page==0 && model.hasNetworkIssue) {
                            HStack(alignment:.top) {
                                Image(systemName:"exclamationmark.circle")
                                GuideIssue(model:model,message:model.error)
                                Spacer()
                                Button { model.clearNetworkIssue();model.error="" } label:{Image(systemName:"xmark")}.buttonStyle(.plain)
                            }.foregroundStyle(coral)
                        }
                        if !model.note.isEmpty {
                            GuideFeedback(model:model).font(.callout).foregroundStyle(secondary)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
                HStack(spacing:12) {
                    Label(model.network=="headscale" ? tr("IP 直连") : model.network=="tailnet" ? tr("Tailscale 私网"):tr("局域网"),systemImage:"lock.shield")
                    Spacer()
                    Button(tr("新手引导")) {
                        model.refresh()
                        UserDefaults.standard.set(true,forKey:"setupOpen")
                        page=4
                    }.buttonStyle(.plain).foregroundStyle(mint)
                    Button(tr("退出应用")) { PermissionReturn.clear(); NSApp.terminate(nil) }.buttonStyle(.plain)
                }.font(.caption).foregroundStyle(secondary)
            }
        }.padding(.horizontal,24).padding(.vertical,22)
        .frame(width:492,height:590)
        .background(Color(red:0.044,green:0.065,blue:0.077))
        .preferredColorScheme(.dark).tint(mint)
        .animation(.easeOut(duration:0.17),value:page)
        .onAppear { model.visiblePage=page }
        .sheet(item:$model.guideArticle) { topic in
            GuideArticle(model:model,topic:topic)
        }
        .onChange(of:page) { _,newPage in model.visiblePage=newPage }
        .alert(tr("撤销配对？"),isPresented:Binding(get:{revoke != nil},set:{if !$0 {revoke=nil}}),presenting:revoke) { id in
            Button(tr("撤销"),role:.destructive) {model.send(id=="all" ? "revoke-all":"revoke "+id)}
            Button(tr("取消"),role:.cancel){}
        } message:{ _ in Text(tr("对应手机的串流和新版内置登录授权将结束。外部查看器的会话需在系统屏幕共享中单独关闭。")) }
        .alert(tr("停止主机"),isPresented:$confirmStop) {
            Button(tr("停止并保留手机麦克风")){model.stop()}
            Button(tr("已结束监听，停止并恢复原输入")){model.stop(restoreAudio:true)}
            Button(tr("取消"),role:.cancel){}
        } message:{ Text(tr("恢复原输入可能让正在监听的应用接收环境声音。")) }
        .alert(tr("恢复 Mac 原输入？"),isPresented:$confirmInput) {
            Button(tr("已结束监听，恢复原输入")){model.restoreInput(confirmed:true)}
            Button(tr("取消"),role:.cancel){}
        } message:{Text(tr("请先确认 Skydive 已停止监听。"))}
    }

    private func networkGuide() {
        setupStep=1
        UserDefaults.standard.set(true,forKey:"setupOpen")
        page=4
    }

    @ViewBuilder private var home:some View {
        if model.hasNetworkIssue {
            NetworkRecovery(model:model,guide:networkGuide)
        } else {
            startPanel
        }
        connectionPanel
    }

    private var startPanel:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:16) {
                Image(systemName:model.speaking ? "waveform" : "macbook.and.iphone")
                    .font(.system(size:38,weight:.regular)).foregroundStyle(model.speaking ? coral : mint)
                VStack(alignment:.leading,spacing:6) {
                    Text(model.locked ? tr("已暂停共享") : model.active.isEmpty ? (model.online ? tr("可随时重连"):tr("手机配对")):tr("已连接 · ")+String(model.active.prefix(8)).uppercased())
                        .font(.system(size:20,weight:.semibold))
                    Text(model.locked ? tr("解锁后可恢复连接") : model.online ? tr("仅在手机连接后共享画面") : tr("启动主机后，用手机扫码配对一次。"))
                        .font(.callout).foregroundStyle(secondary)
                }
            }
            if !model.readyForScreen {
                Button(tr("允许屏幕录制")) {model.askScreen()}.buttonStyle(ActionStyle(primary:true))
            } else {
                HStack(spacing:10) {
                    if model.online {
                        if model.active.isEmpty && !model.locked {
                            Button(tr("添加手机")) {copied=false;model.send("pair")}
                                .buttonStyle(ActionStyle(primary:true))
                        }
                        Button(tr("停止主机")) {
                            if model.usingMic && model.savedInput {confirmStop=true} else {model.stop()}
                        }.buttonStyle(ActionStyle(destructive:true))
                    } else {
                        Button(model.started ? status:tr("启动主机")) {model.start()}
                            .buttonStyle(ActionStyle(primary:true)).disabled(model.started)
                    }
                }
            }
        }.padding(17).background(card,in:RoundedRectangle(cornerRadius:18))
    }

    @ViewBuilder private var connectionPanel:some View {
        VStack(alignment:.leading,spacing:12) {
            choice(tr("连接方式")) {
                NetworkPicker(model:model).frame(width:308)
            }
            if model.network=="headscale" {
                DirectAddress(model:model)
            }
            choice(tr("共享屏幕")){
                Picker("",selection:$model.currentScreen) {
                    Text(tr("主显示器")).tag("main")
                    ForEach(model.screens.keys.sorted(),id:\.self){id in
                        Text(model.screens[id] ?? id).tag(id)
                    }
                }.labelsHidden().frame(width:255)
            }
            choice(tr("手机声音")){
                Picker("",selection:$model.mode) {
                    Text(tr("仅测音")).tag("meter")
                    Text(tr("手机麦克风")).tag("mobile")
                    Text(tr("关闭音频")).tag("off")
                }.labelsHidden().pickerStyle(.segmented).frame(width:255)
            }
        }.disabled(model.started).padding(15).background(card,in:RoundedRectangle(cornerRadius:15))
        if model.network != "tailnet" && model.active.isEmpty {FirewallTip(model:model)}
        if !model.online && !model.hasNetworkIssue {
            Button(action:networkGuide) {
                Label(tr("连接教程"),systemImage:"book")
            }.buttonStyle(.plain).foregroundStyle(mint)
        }
        if model.mode=="mobile" {
            if !model.hasMic {
                DriverHelp(model:model)
            } else if !model.usingMic {
                Button(tr("将 Mac 声音输入切换到手机")) {model.changeInput()}.buttonStyle(ActionStyle())
            } else {
                Label(tr("当前输入为 Skydive Mobile Mic"),systemImage:"mic.fill").foregroundStyle(mint)
            }
        }
        HStack {
            Button(tr("打开 Skydive")) {model.perform("open")}.buttonStyle(ActionStyle())
            Button(tr("结束监听")) {model.perform("end")}.buttonStyle(ActionStyle())
        }
        Text(model.online ? tr("关闭窗口后主机会在菜单栏待命。手机停止送音不会结束 Skydive 监听。"):
            model.network=="headscale" ? tr("使用 Mac 的 Tailscale IPv4 直连，扫码验证证书。适用于 Tailscale 和 Headscale。") :
            model.network=="tailnet" ? tr("使用 Headscale 或未启用 MagicDNS 时，请选择「IP 直连」。") :
            tr("手机和 Mac 需要在同一网络。外出前请改用 Tailscale 重新配对。"))
            .foregroundStyle(secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
    }

    private func choice<C:View>(_ label:String,@ViewBuilder content:()->C) -> some View {
        HStack{Text(label);Spacer();content()}
    }
    private var pairing:some View {
        VStack(spacing:15) {
            Text(tr("配对新手机")).font(.title2.bold())
            Text(tr("手机打开 Skydive Mobile，点「扫描配对码」。")).foregroundStyle(secondary)
            if let image=Self.qr(model.pairLink) {
                Image(nsImage:image).interpolation(.none).resizable().frame(width:240,height:240)
                    .padding(22).background(.white,in:RoundedRectangle(cornerRadius:18))
            }
            TimelineView(.periodic(from:.now,by:1)){ _ in
                let secs=max(0,Int(model.expires.timeIntervalSinceNow))
                Text(String(format:tr("一次有效  ·  %d:%02d"),secs/60,secs%60)).monospacedDigit().foregroundStyle(mint)
            }
            HStack {
                Button(copied ? tr("已复制"):tr("复制配对链接")) {
                    let board=NSPasteboard.general
                    board.prepareForNewContents(with:.currentHostOnly)
                    board.setString(model.pairLink,forType:.string)
                    let stamp=board.changeCount
                    copied=true
                    DispatchQueue.main.asyncAfter(deadline:.now()+60) {
                        if board.changeCount==stamp {board.clearContents()}
                    }
                }.buttonStyle(ActionStyle())
                Button(tr("取消配对")) {model.hideCode()}.buttonStyle(ActionStyle())
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    static func qr(_ text:String)->NSImage? {
        let filter=CIFilter.qrCodeGenerator()
        filter.message=Data(text.utf8)
        filter.correctionLevel="M"
        guard let image=filter.outputImage?.transformed(by:CGAffineTransform(scaleX:8,y:8)),
              let cg=CIContext().createCGImage(image,from:image.extent) else{return nil}
        return NSImage(cgImage:cg,size:NSSize(width:cg.width,height:cg.height))
    }

    @ViewBuilder private var devices:some View {
        if model.devices.isEmpty {
            VStack(spacing:18){
                Image(systemName:"iphone").font(.system(size:42)).foregroundStyle(mint)
                Text(model.online ? tr("暂无已配对的手机"):tr("启动主机后查看已配对的手机"))
                Button(model.online ? tr("添加手机"):tr("返回主机")) {
                    if model.online {copied=false;model.send("pair")} else {page=0}
                }.buttonStyle(ActionStyle(primary:true)).frame(width:180).disabled(model.locked)
            }.padding(.top,88).frame(maxWidth:.infinity)
        } else {
            ForEach(model.devices,id:\.self){id in
                HStack(spacing:12){
                    Image(systemName:"iphone").font(.title2).foregroundStyle(mint)
                    VStack(alignment:.leading,spacing:4){
                        Text(model.active==id ? tr("正在连接的手机"):tr("已配对手机"))
                        Text(id.uppercased()).font(.system(.caption,design:.monospaced)).foregroundStyle(secondary)
                    }
                    Spacer()
                    Button(tr("撤销")){revoke=id}.disabled(!model.online)
                }.padding(14).background(card,in:RoundedRectangle(cornerRadius:13))
            }
            Button(tr("添加另一部手机")){copied=false;model.send("pair")}
                .buttonStyle(ActionStyle()).disabled(!model.online || !model.active.isEmpty || model.locked)
            Button(tr("撤销全部配对")){revoke="all"}.buttonStyle(ActionStyle(destructive:true)).disabled(!model.online)
            Text(tr("每台手机使用独立密钥。一次只允许一台手机观看。")).foregroundStyle(secondary)
        }
    }

    private var remoteLogin: some View {
        VStack(alignment:.leading,spacing:15) {
            Label(tr("锁屏后，从手机登录"),systemImage:"lock.desktopcomputer")
                .font(.title3.bold())
            Text(tr("锁屏时停止画面和语音。只有已配对的手机能检查状态。"))
                .foregroundStyle(secondary)
            VStack(alignment:.leading,spacing:13) {
                Label(model.sharingDetected ? tr("检测到系统屏幕共享服务") : model.checkedSharing ? tr("未检测到系统屏幕共享") : tr("正在检查系统服务"),
                      systemImage:model.sharingDetected ? "checkmark.circle" : "exclamationmark.circle")
                    .foregroundStyle(model.sharingDetected ? mint:coral)
                Text(tr("在系统设置的「通用 → 共享」中打开屏幕共享，访问范围选「仅这些用户」，只添加自己的 Mac 账号。保留 Mac 账户认证，使用 Tailscale 私网连接。"))
                    .font(.callout).foregroundStyle(secondary).fixedSize(horizontal:false,vertical:true)
                HStack {
                    Button(tr("打开共享设置")){model.openSharingSettings()}.buttonStyle(ActionStyle(primary:true))
                    Button(tr("重新检查")){model.checkSharing()}.buttonStyle(ActionStyle())
                }
            }.padding(15).background(card,in:RoundedRectangle(cornerRadius:15))
            if model.network != "tailnet" {
                Text(tr("屏幕共享用于远程登录锁定的 Mac。选择 Tailscale 域名模式配对后，仅对自己的账户开启。IP 直连和同一网络模式下，请先在 Mac 本机解锁。"))
                    .font(.callout).fixedSize(horizontal:false,vertical:true)
            }
            Text(tr("验证远程访问")).font(.headline)
            Text(tr("1. 两端登录同一 Tailscale 账号，选择 Tailscale 域名模式配对。\n\n2. Mac 锁屏后，手机点「连接 Mac → 在 App 内登录」，使用自己的 Mac 账户并选择当前桌面。\n\n3. 解锁后自动切回高清。多屏时可切换视图。断开或切到后台可能使 Mac 重新锁屏。"))
                .font(.callout).fixedSize(horizontal:false,vertical:true)
            Text(tr("仅在可信网络中使用屏幕共享。请关闭手机 Wi-Fi，通过移动网络验证连接。"))
                .foregroundStyle(secondary).font(.caption).fixedSize(horizontal:false,vertical:true)
        }
    }

    @ViewBuilder private var settings:some View {
        VStack(alignment:.leading,spacing:14){
            Text(tr("登录时启动可在进入 Mac 账户后打开主机。自动切换输入会影响使用系统麦克风的其他应用。两项都可在「设置」关闭。")).font(.callout).foregroundStyle(secondary).fixedSize(horizontal:false,vertical:true)
            Toggle(tr("登录时启动"),isOn:Binding(get:{model.login},set:model.setLogin))
            Toggle(tr("主机启动时打开 Skydive"),isOn:$model.launchSky)
            Toggle(tr("允许已配对手机打开 Skydive 和发送语音快捷键"),isOn:$model.allowActions)
            Toggle(tr("允许已配对手机操控鼠标（需要辅助功能）"),isOn:$model.allowClicks)
            Toggle(tr("手机麦克风模式下自动切换 Mac 输入"),isOn:$model.switchMic).disabled(model.started)
            Divider()
            choice(tr("串流宽度")) {
                Picker("",selection:$model.width) {
                    Text(tr("1280 · 省流")).tag(1280)
                    Text(tr("1920 · 标准")).tag(1920)
                    Text(tr("2560 · 高清")).tag(2560)
                    Text(tr("3024 · 超清")).tag(3024)
                }.labelsHidden().frame(width:210)
            }.disabled(model.started)
            Text(tr("文字偏小可选 3024 · 超清。网络不稳定时选 1280 · 省流。更改前请先停止主机。"))
                .font(.caption).foregroundStyle(secondary).fixedSize(horizontal:false,vertical:true)
        }.toggleStyle(.switch).padding(15).background(card,in:RoundedRectangle(cornerRadius:15))
        VStack(spacing:13) {
            choice(model.readyForScreen ? tr("屏幕录制已允许"):tr("未允许屏幕录制")) {
                Button(tr("系统设置")){model.privacy("ScreenCapture")}
            }
            choice(model.access ? tr("辅助功能已允许"):tr("辅助功能 · 快捷键和点击需要")) {
                Button(tr("系统设置")){model.privacy("Accessibility")}
            }
            choice(model.hasMic ? tr("已安装 Skydive Mobile Mic"):tr("未检测到手机麦克风")) {
                Button(tr("声音设置")){NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Sound-Settings.extension")!)}
            }
            choice(tr("麦克风与权限")) {
                Button(tr("刷新")){model.refresh()}
                Button(tr("恢复原输入")){confirmInput=true}.disabled(model.started || !model.savedInput)
            }
        }.padding(15).background(card,in:RoundedRectangle(cornerRadius:15))
        Text(tr("更改串流设置前请先停止主机。Mac 需保持唤醒、登录且已解锁。首次使用请先在 ChatGPT 中完成 Skydive 授权。"))
            .foregroundStyle(secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
    }
}
