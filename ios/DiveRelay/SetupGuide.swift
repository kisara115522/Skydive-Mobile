import SwiftUI

struct GuideStep: Decodable {
    struct Topic:Decodable {let title,body,open:String}
    let help:[Topic]
    let title, body, image: String
    let ios: String?
    let examples: [String]?
    let actions: [String]

    static func load() throws -> [GuideStep] {
        guard let url=Bundle.main.url(forResource:AppLanguage.english ? "steps.en":"steps",withExtension:"json",subdirectory:"guide")
        else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode([GuideStep].self,from:Data(contentsOf:url))
    }

    var picture: UIImage? { screenshot(image) }
    func screenshot(_ image:String) -> UIImage? {
        guard let url=Bundle.main.url(forResource:image,withExtension:"png",subdirectory:AppLanguage.english ? "guide/en":"guide") else {return nil}
        return UIImage(contentsOfFile:url.path)
    }
}

struct SetupGuide: View {
    let pages: [GuideStep]
    let pick: (String) -> Void
    private let target:String?
    private let allowPairing:Bool
    @State private var index:Int
    init(pages:[GuideStep],target:String?=nil,allowPairing:Bool=true,pick:@escaping (String)->Void) {
        self.pages=pages
        self.pick=pick
        self.target=target
        self.allowPairing=allowPairing
        _index=State(initialValue:pages.firstIndex {step in step.help.contains {$0.open==target}} ?? 0)
    }
    private var focused:GuideStep.Topic? {step.help.first {$0.open==target}}
    private var screenshot:String {
        switch target {
        case "direct":return "direct"
        case "firewall":return "firewall"
        case "dns","tailscale":return "tailscale"
        default:return step.image
        }
    }
    @Environment(\.dismiss) private var dismiss
    private let mint=Color(red:0.51,green:0.95,blue:0.78)
    private let links=[
        "tailscale":(tr("下载 Tailscale"),"https://tailscale.com/download"),
        "dns":(tr("打开 DNS 控制台"),"https://login.tailscale.com/admin/dns"),
        "source":(tr("查看源码与安装步骤"),AppLanguage.english ? "https://github.com/kisara115522/Skydive-Mobile":"https://github.com/kisara115522/Skydive-Mobile/blob/main/README.zh-CN.md"),
        "releases":(tr("下载最新安装包"),"https://github.com/kisara115522/Skydive-Mobile/releases")
    ]
    private var step: GuideStep { pages[index] }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Menu {
                    ForEach(pages.indices,id:\.self) { i in
                        Button("\(i+1)  "+pages[i].title) {index=i}
                    }
                } label: {
                    Label(tr("图文教程")+"   \(index+1) / \(pages.count)",systemImage:"list.bullet")
                }
                Spacer()
                Button(tr("关闭")){dismiss()}.foregroundStyle(.white)
            }
            ProgressView(value:Double(index+1),total:Double(pages.count))
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text(step.title).font(.title2.bold())
                    if let topic=focused {
                        Text(topic.title).font(.headline).foregroundStyle(mint)
                        Text(topic.body).font(.body).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                        if let shot=step.screenshot(screenshot) {
                            Image(uiImage:shot).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius:14)).accessibilityLabel(topic.title)
                        }
                        Divider()
                    }
                    Text([step.body,step.ios].compactMap{$0}.joined(separator:"\n\n"))
                        .font(.body).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                    ForEach(step.actions,id:\.self) { action in
                        if let (title,address)=links[action],let url=URL(string:address) {
                            Link(destination:url){Label(title,systemImage:"arrow.up.right.square")}
                        } else if action=="settings" {
                            Button(tr("打开本机设置")){
                                UIApplication.shared.open(URL(string:UIApplication.openSettingsURLString)!)
                            }
                        } else if allowPairing && (action=="scan" || action=="photo") {
                            Button(action=="scan" ? tr("扫码配对"):tr("从相册识别")) {pick(action)}
                        }
                    }.buttonStyle(.bordered).controlSize(.large)
                    if step.help.contains(where:{$0.open != target}) {
                        Text(tr("权限与常见问题")).font(.headline)
                    }
                    ForEach(step.help.filter {$0.open != target},id:\.open) {topic in
                        DisclosureGroup(topic.title) {
                            Text(topic.body).font(.callout).lineSpacing(3)
                                .fixedSize(horizontal:false,vertical:true).padding(.vertical,6)
                        }.padding(12).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
                    }
                    if focused==nil,let picture=step.picture {
                        Image(uiImage:picture).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:14))
                            .accessibilityLabel(tr("操作截图 · ")+step.title)
                    }
                    ForEach(focused==nil ? (step.examples ?? []):[],id:\.self) { key in
                        if let shot=step.screenshot(key) {
                            Text(key=="tailscale" ? "Tailscale":tr("IP 直连")).font(.headline)
                            Image(uiImage:shot).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:14))
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8)
            }.id(index)
            HStack {
                Button(tr("上一步")){index-=1}.disabled(index==0).buttonStyle(.bordered)
                Spacer()
                Button(index+1==pages.count ? tr("完成"):tr("下一步")) {
                    if index+1==pages.count {dismiss()} else {index+=1}
                }.buttonStyle(.borderedProminent).foregroundStyle(.black)
            }.controlSize(.large)
        }.padding(20).background(Color(red:0.044,green:0.065,blue:0.077).ignoresSafeArea())
            .tint(mint).preferredColorScheme(.dark)
    }
}
