import SwiftUI

private enum TailscaleHelp {
    static let download = URL(string:"https://tailscale.com/download")!
    static let dns = URL(string:"https://login.tailscale.com/admin/dns")!
    static let machines = URL(string:"https://login.tailscale.com/admin/machines")!
    static let serve = URL(string:"https://tailscale.com/docs/features/tailscale-serve")!

    @MainActor static func openClient() {
        let workspace = NSWorkspace.shared
        for id in ["io.tailscale.ipn.macsys", "io.tailscale.ipn.macos"] {
            if let app = workspace.urlForApplication(withBundleIdentifier:id) {
                workspace.openApplication(at:app,configuration:.init())
                return
            }
        }
        workspace.open(download)
    }
}

struct NetworkPicker: View {
    @ObservedObject var model: HostModel
    var body: some View {
        Picker(tr("连接方式"), selection:$model.network) {
            Text("Tailscale").tag("tailnet")
            Text(tr("IP 直连")).tag("headscale")
            Text(tr("同一网络")).tag("lan")
        }.labelsHidden().pickerStyle(.segmented).disabled(model.started)
    }
}

struct DirectAddress: View {
    @ObservedObject var model: HostModel
    var body: some View {
        HStack {
            Text(tr("本机私网 IPv4"))
            Spacer()
            if model.online {
                Text(model.boundAddress).monospacedDigit().textSelection(.enabled)
            } else {
                TextField(tr("留空自动识别"), text:$model.directIP)
                    .textFieldStyle(.roundedBorder).frame(width:190)
                    .accessibilityLabel(tr("本机私网 IPv4"))
                if !model.directIP.isEmpty {
                    Button(tr("自动")) { model.directIP="" }
                }
            }
        }.disabled(model.started && !model.online)
    }
}

struct TailscaleGuide: View {
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            Text(tr("1. 在 Mac 和手机上打开 Tailscale，用同一账号登录，打开连接开关。两端都应显示 Connected。"))
            HStack {
                Link(tr("下载 Tailscale ↗"),destination:TailscaleHelp.download)
                Spacer()
                Button(tr("打开 Tailscale")) { TailscaleHelp.openClient() }
            }
            Text(tr("VPN 配置用于让手机在外出时访问同一私网里的 Mac。首次连接时按提示允许。")).font(.callout)
            Divider()
            Text(tr("2. 打开下方 DNS 控制台。找到 MagicDNS，点击 Enable MagicDNS。已开启可跳过。"))
            Text(tr("3. 下滑至 HTTPS Certificates，点击 Enable HTTPS 并确认。已显示 Disable HTTPS 表示已开启。"))
            Text(tr("证书签发后设备域名会公开。若设备名称含有隐私信息，请先改名。"))
                .font(.caption).foregroundStyle(.secondary)
            Link(tr("打开 DNS 控制台 ↗"),destination:TailscaleHelp.dns)
            Text(tr("4. 返回此窗口，选好屏幕，点「下一步 → 启动主机 → 添加手机」，用手机扫码。"))
        }.fixedSize(horizontal:false,vertical:true)
    }
}

struct NetworkRecovery: View {
    @ObservedObject var model: HostModel
    let guide: () -> Void
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(alignment:.top) {
                Image(systemName:"exclamationmark.circle")
                GuideIssue(model:model,message:model.error,action:model.networkAction)
                Spacer(minLength:2)
                Button {model.clearNetworkIssue()} label: {Image(systemName:"xmark")}
                    .buttonStyle(.plain).accessibilityLabel(tr("关闭"))
            }.foregroundStyle(Color.orange)
            ViewThatFits(in:.horizontal) {
                HStack(spacing:12) { actions }
                VStack(alignment:.leading,spacing:8) { actions }
            }
            Button(tr("重试启动主机")) {model.start()}.buttonStyle(ActionStyle(primary:true)).disabled(model.started)
        }.padding(13).background(Color.orange.opacity(0.07),in:RoundedRectangle(cornerRadius:15))
    }
    @ViewBuilder private var actions:some View {
        switch model.networkAction {
        case "install":
            Link(tr("下载 Tailscale ↗"),destination:TailscaleHelp.download)
        case "connect","account":
            Button(tr("打开 Tailscale")) { TailscaleHelp.openClient() }
        case "approval" where model.network=="tailnet":
            Link(tr("打开设备管理 ↗"),destination:TailscaleHelp.machines)
        case "dns","serve":
            Link(tr("打开 DNS 控制台 ↗"),destination:TailscaleHelp.dns)
            if model.networkAction=="serve" {
                Link(tr("查看 Serve 设置 ↗"),destination:TailscaleHelp.serve)
            } else {
                Button(tr("改用 IP 直连")) {model.network="headscale";model.start()}.disabled(model.started)
            }
        case "address":
            if !model.directIP.isEmpty {
                Button(tr("改用自动识别")) {model.directIP=""}.disabled(model.started)
            }
        default: EmptyView()
        }
        Button(tr("连接教程")) {guide()}
    }
}
