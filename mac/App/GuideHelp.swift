import SwiftUI

/// Only fixed native destinations can be opened from the offline help catalog.
struct GuideTopic:Decodable {
    let title,body,open:String
    private struct Section:Decodable {let help:[GuideTopic]}
    private static func load(_ name:String)->[GuideTopic] {
        guard let file=Bundle.main.url(forResource:name,withExtension:"json",subdirectory:"guide"),
              let data=try? Data(contentsOf:file),
              let sections=try? JSONDecoder().decode([Section].self,from:data) else {return []}
        return sections.flatMap(\.help)
    }
    private static let english=load("steps.en"),chinese=load("steps")
    static var all:[GuideTopic] {AppLanguage.english ? english:chinese}
}

struct GuideHelp:View {
    @ObservedObject var model:HostModel
    let keys:[String]
    @State private var expanded:Set<String>=[]
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            ForEach(GuideTopic.all.filter {keys.contains($0.open)},id:\.open) {topic in
                DisclosureGroup(isExpanded:Binding(get:{expanded.contains(topic.open)},set:{ value in
                    if value {expanded.insert(topic.open)} else {expanded.remove(topic.open)}
                })) {
                    VStack(alignment:.leading,spacing:9) {
                        Text(topic.body).font(.callout).fixedSize(horizontal:false,vertical:true)
                        destination(topic.open)
                    }.padding(.top,6).frame(maxWidth:.infinity,alignment:.leading)
                } label: {
                    Text(topic.title).font(.callout.weight(.medium)).fixedSize(horizontal:false,vertical:true)
                }
            }
        }.padding(13).background(Color.white.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
    }
    @ViewBuilder func destination(_ key:String)->some View {
        switch key {
        case "screen": Button(tr("打开录屏设置")){model.privacy("ScreenCapture")}
        case "local": Button(tr("打开本地网络权限")){model.privacy("LocalNetwork")}
        case "firewall": Button(tr("打开网络设置")){model.openFirewallSettings()}
        case "sound","driver": Button(tr("打开声音设置")){model.openSettings("com.apple.Sound-Settings.extension",path:tr("声音 → 输入"))}
        case "access","mouse": Button(tr("打开辅助功能")){model.privacy("Accessibility")}
        case "chatgpt": Button(tr("打开 Skydive")){model.perform("open")}
        case "sharing": Button(tr("打开共享设置")){model.openSharingSettings()}
        case "dns": Link(tr("打开 DNS 控制台 ↗"),destination:URL(string:"https://login.tailscale.com/admin/dns")!)
        case "tailscale": Link(tr("下载 Tailscale ↗"),destination:URL(string:"https://tailscale.com/download")!)
        default: EmptyView()
        }
    }
}

struct FirewallTip:View {
    @ObservedObject var model:HostModel
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            Label(tr("RelayHost.app 是手机连接组件。防火墙询问是否接收传入连接时，请点「允许」。"),systemImage:"network")
                .fixedSize(horizontal:false,vertical:true)
            Button(tr("误点了拒绝？打开网络设置 → 防火墙 → 选项")){model.openFirewallSettings()}
                .buttonStyle(.plain).foregroundStyle(Color(red:0.51,green:0.95,blue:0.78))
                .fixedSize(horizontal:false,vertical:true)
        }.font(.callout)
    }
}
