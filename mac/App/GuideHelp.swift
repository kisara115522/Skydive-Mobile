import SwiftUI

/// Only fixed native destinations can be opened from the offline help catalog.
struct GuideTopic:Decodable,Identifiable {
    var id:String {open}
    var image:String?
    var imageName:String {
        switch open {
        case "direct","firewall":return open
        case "tailscale","dns":return "tailscale"
        default:return image ?? "host"
        }
    }
    let title,body,open:String
    private struct Section:Decodable {let help:[GuideTopic];let image:String}
    private static func load(_ name:String)->[GuideTopic] {
        guard let file=Bundle.main.url(forResource:name,withExtension:"json",subdirectory:"guide"),
              let data=try? Data(contentsOf:file),
              let sections=try? JSONDecoder().decode([Section].self,from:data) else {return []}
        return sections.flatMap { section in
            section.help.map { entry in
                var value=entry
                value.image=section.image
                return value
            }
        }
    }
    private static let english=load("steps.en"),chinese=load("steps")
    static var all:[GuideTopic] {AppLanguage.english ? english:chinese}
    static func issue(_ message:String,action:String="") -> GuideTopic? {
        let key:String
        switch action {
        case "install","connect","approval","account":key="tailscale"
        case "address":key="direct"
        case "dns","serve":key="dns"
        case "port","firewall","sharing","sound","access","local","screen":key=action
        default:key=GuideRoute.topic(message) ?? "offline"
        }
        return all.first {$0.open==key}
    }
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
            Button(tr("管理访问权限 · 网络 → 防火墙 → 选项")){model.openFirewallSettings()}
                .buttonStyle(.plain).foregroundStyle(Color(red:0.51,green:0.95,blue:0.78))
                .fixedSize(horizontal:false,vertical:true)
        }.font(.callout)
    }
}

struct GuideIssue:View {
    @ObservedObject var model:HostModel
    let message:String
    var action=""
    var body:some View {
        Button {
            model.guideArticle=GuideTopic.issue(message,action:action)
        } label:{
            VStack(alignment:.leading,spacing:6) {
                Text(tr(message)).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                Label(tr("查看图文教程"),systemImage:"book")
                    .font(.callout.weight(.semibold)).foregroundStyle(Color(red:0.51,green:0.95,blue:0.78))
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct GuideFeedback:View {
    @ObservedObject var model:HostModel
    var body:some View {
        if model.actionFailed || GuideRoute.topic(model.note) != nil {
            GuideIssue(model:model,message:model.note)
        } else {
            Text(tr(model.note)).fixedSize(horizontal:false,vertical:true)
        }
    }
}

struct GuideArticle:View {
    @ObservedObject var model:HostModel
    let topic:GuideTopic
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Label(tr("图文教程"),systemImage:"book").foregroundStyle(.secondary)
                Spacer()
                Button(tr("关闭")){dismiss()}.keyboardShortcut(.cancelAction)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Text(topic.title).font(.title2.bold())
                    Text(topic.body).font(.system(size:14)).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                    GuideHelp(model:model,keys:[]).destination(topic.open)
                    if let file=Bundle.main.url(forResource:topic.imageName,withExtension:"png",
                        subdirectory:AppLanguage.english ? "guide/en":"guide"),
                       let picture=NSImage(contentsOf:file) {
                        Image(nsImage:picture).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius:14)).accessibilityLabel(topic.title)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }.padding(20).frame(width:460,height:545).preferredColorScheme(.dark)
    }
}
