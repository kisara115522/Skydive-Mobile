import UIKit
import SwiftUI
import AVFoundation
import VisionKit
import PhotosUI
import UniformTypeIdentifiers

private let mint = UIColor(red: 0.51, green: 0.95, blue: 0.78, alpha: 1)
private let coral = UIColor(red: 1, green: 0.58, blue: 0.49, alpha: 1)
private let panel = UIColor(red: 0.09, green: 0.12, blue: 0.13, alpha: 0.92)

private func label(_ text: String, _ size: CGFloat, _ color: UIColor = .white, _ weight: UIFont.Weight = .regular) -> UILabel {
    let l = UILabel()
    l.text = text
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    l.numberOfLines = 0
    return l
}

private func button(_ caption: String, _ icon: String, filled: Bool = false) -> UIButton {
    var style = UIButton.Configuration.filled()
    style.title = caption
    style.image = UIImage(systemName: icon)
    style.imagePadding = caption.isEmpty ? 0 : 7
    style.baseBackgroundColor = filled ? mint : panel
    style.baseForegroundColor = filled ? .black : .white
    style.cornerStyle = .large
    style.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
    style.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
        var result = attrs
        result.font = .systemFont(ofSize: filled ? 17 : 14, weight: .semibold)
        return result
    }
    return UIButton(configuration: style)
}

private final class DevicesGlyph: UIView {
    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.translateBy(x: bounds.midX - 103, y: bounds.midY - 58)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(3.5)
        ctx.setStrokeColor(mint.cgColor)
        func box(_ rect: CGRect, _ radius: CGFloat) {
            ctx.addPath(UIBezierPath(roundedRect: rect, cornerRadius: radius).cgPath)
            ctx.strokePath()
        }
        func stroke(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
            ctx.move(to: CGPoint(x: x1, y: y1))
            ctx.addLine(to: CGPoint(x: x2, y: y2))
            ctx.strokePath()
        }
        box(CGRect(x: 12, y: 6, width: 159, height: 97), 9)
        stroke(4, 104, 179, 104)
        stroke(12, 108, 171, 108)
        ctx.setFillColor(UIColor.black.cgColor)
        ctx.fill(CGRect(x: 143, y: 27, width: 57, height: 90))
        box(CGRect(x: 150, y: 34, width: 48, height: 80), 10)
        stroke(168, 41, 180, 41)
        stroke(168, 107, 180, 107)
        ctx.setLineWidth(5)
        for (i, value) in [5, 13, 21, 11, 17, 8, 4].enumerated() {
            let x = CGFloat(53 + i*10)
            stroke(x, 55-CGFloat(value), x, 55+CGFloat(value))
        }
    }
}

final class RelayController: UIViewController, DataScannerViewControllerDelegate, PHPickerViewControllerDelegate {
    private let home = UIScrollView()
    private let landing = UIStackView()
    private let brand = UIStackView()
    private let language = button("", "globe")
    private let more = button("", "ellipsis")
    private let pasteLink = button(tr("粘贴链接"), "doc.on.clipboard")
    private let photoCode = button(tr("从相册识别"), "photo.on.rectangle")
    private var guideDestinations=[ObjectIdentifier:String]()
    private let guide = button(tr("图文教程"), "book")
    private let alternatives = UIStackView()
    private var imageSelection: UUID?
    private var imageLoading: Progress?
    private var expanded = false
    private let intro = tr("使用自己 Mac 上的配对码或链接")
    private lazy var info = label(intro, 15, .lightGray)
    private let savedHost = label("", 16, mint, .semibold)
    private let heading = label(tr("连接你的 Mac"), 34, .white, .bold)
    private let loginHelp = button(tr("远程登录"), "lock")
    private let exitLock = button(tr("返回"), "chevron.left")
    private var macLock: MacLock?
    private var desktopGrant: DesktopGrant?
    private var desktop: DesktopViewer?
    private var checkTimeout: DispatchWorkItem?
    private var loginReturn = LoginReturn()
    private let connectSaved = button(tr("连接 Mac"), "desktopcomputer", filled: true)
    private let forget = button(tr("忘记此 Mac"), "link.badge.minus")
    private let cancelRetry = button(tr("取消重连"), "xmark")
    var store = DeviceStore()
    private var retryTicket: DispatchWorkItem?
    private var retries = 0
    private var allowReconnect = false
    private var inactive = false
    private var saveFailed = false
    private var hasSavedHost = false
    private let scan = button(tr("扫描配对码"), "qrcode.viewfinder", filled: true)
    private var surface = VideoSurface()
    private var frozen: VideoSurface?
    private var frozenWithMic=false
    private let offline = UIView()
    private let retryButton = button(tr("重新连接"), "arrow.clockwise", filled: true)
    private let retryReason = label("", 14, .lightGray)
    private let stage = UIView()
    private let head = UIStackView()
    private let tools = UIStackView()
    private let badge = label(tr("连接中"), 13, mint, .semibold)
    private let skydive = button("Skydive", "chevron.down")
    private let notice = label("", 14, .white, .medium)
    private var noticeWork: DispatchWorkItem?
    private var awaitingMac = false
    private let fps = label("", 12, .white, .medium)
    private let disconnectButton = button(tr("断开"), "xmark")
    private let operate = button(tr("操控"), "cursorarrow")
    private var controlling = false
    private var clickAllowed = false
    private var pointerAllowed = false
    private let hotspot = UIView(frame: CGRect(x: 0, y: 0, width: 23, height: 23))
    private var cursor = CGPoint(x: 0.5, y: 0.5)
    private var lastDragPoint = CGPoint.zero
    private var dragHeartbeat: Timer?
    private var lastPointerSent = 0.0
    private var lastMotion = 0.0
    private var lastFeedback = 0.0
    private var holdGesture: UILongPressGestureRecognizer?
    private var zoomGesture: UITapGestureRecognizer?
    private let rotate = button("", "rotate.right")
    private let fit = button(tr("全景"), "arrow.up.left.and.down.right")
    private let magnify = button("2×", "plus.magnifyingglass")
    private let talk = button(tr("按住说话"), "mic.fill", filled: true)
    private let tip = label("", 13, .lightGray)
    private let meter = UIProgressView(progressViewStyle: .bar)
    private let privacy = UIView()
    private let audio = Microphone()
    private var relay: Relay?
    private var mode = AudioMode.off
    private var micGranted = AVAudioApplication.shared.recordPermission == .granted
    private var held = false
    private var liveMode = false
    private var pendingLiveTap = false
    private let voiceMode = button(tr("按键语音"), "hand.tap")
    private var canGoLive: Bool { mode == .mobile || mode == .blackhole }
    private var press: UInt32 = 0
    private var turning = false
    private var wide = false
    private var hideWork: DispatchWorkItem?
    private var hiddenHUD = false
    private var cropWork: DispatchWorkItem?
    private var crop = Crop.full
    private var startCrop = Crop.full
    private var lastSent: Double = 0
    private var size = CGSize(width: 16, height: 10)
    private var framesReceived = false
    private var firstFrameTimeout: DispatchWorkItem?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        framesReceived || frozen != nil || desktop != nil ? .allButUpsideDown : .portrait
    }
    private func updateOrientation() {
        setNeedsUpdateOfSupportedInterfaceOrientations()
        if supportedInterfaceOrientations == .portrait {
            view.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
        }
    }

    override var prefersStatusBarHidden: Bool { framesReceived || frozen != nil }
    override var prefersHomeIndicatorAutoHidden: Bool { framesReceived && hiddenHUD }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.addSubview(stage)
        view.addSubview(home)
        view.addSubview(privacy)
        privacy.backgroundColor = .black
        privacy.isHidden = true
        stage.isHidden = true
        buildHome()
        refreshHost()
        buildPlayer()
        for event in [AVAudioSession.interruptionNotification, AVAudioSession.mediaServicesWereLostNotification,
                      AVAudioSession.routeChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(audioChanged(_:)), name: event, object: nil)
        }
    }

    @objc private func audioChanged(_ note: Notification) {
        if note.name == AVAudioSession.routeChangeNotification {
            let code = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard code == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue ||
                  code == AVAudioSession.RouteChangeReason.newDeviceAvailable.rawValue else { return }
        }
        DispatchQueue.main.async { [weak self] in self?.stopSpeaking() }
    }

    private func buildHome() {
        home.backgroundColor = .black
        home.contentInsetAdjustmentBehavior = .never
        let mark = UIImageView(image: UIImage(systemName: "chevron.down.2", withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 22, weight: .heavy)))
        mark.setContentHuggingPriority(.required, for: .horizontal)
        brand.addArrangedSubview(mark)
        let product=label("Skydive Mobile",22,.white,.bold)
        product.numberOfLines=1
        product.adjustsFontSizeToFitWidth=true
        product.minimumScaleFactor=0.70
        brand.addArrangedSubview(product)
        brand.tintColor = mint
        brand.spacing = 9
        brand.alignment = .center
        home.addSubview(brand)
        home.addSubview(more)
        home.addSubview(language)
        language.accessibilityLabel=tr("选择语言")
        language.showsMenuAsPrimaryAction=true
        language.menu=UIMenu(children:zip(AppLanguage.choices,[tr("跟随系统"),"简体中文","English"]).map { code,title in
            UIAction(title:title,state:AppLanguage.selection==code ? .on : .off) { [weak self] _ in
                guard let self,self.relay==nil,self.desktop==nil,!self.inactive else {return}
                self.cancelImage()
                (self.view.window?.windowScene?.delegate as? SceneDelegate)?.useLanguage(code)
            }
        })
        more.accessibilityLabel = tr("更多选项")
        more.addAction(UIAction { [weak self] _ in self?.toggleOptions() }, for: .touchUpInside)

        let image = DevicesGlyph()
        image.backgroundColor = .black
        image.isOpaque = true
        image.contentMode = .redraw
        image.heightAnchor.constraint(equalToConstant: 122).isActive = true
        let privacyText = label(tr("仅连接自己的 Mac  ·  麦克风默认关闭"), 13, .secondaryLabel)
        for field in [heading, privacyText, savedHost, info] { field.textAlignment = .center }
        savedHost.lineBreakMode = .byTruncatingMiddle
        savedHost.numberOfLines = 1
        heading.adjustsFontSizeToFitWidth = true
        heading.minimumScaleFactor = 0.8
        heading.numberOfLines = 1
        scan.addTarget(self, action: #selector(startScan), for: .touchUpInside)
        guide.addAction(UIAction { [weak self] _ in self?.showGuide() }, for:.touchUpInside)
        photoCode.addAction(UIAction { [weak self] _ in self?.pickScreenshot() }, for: .touchUpInside)
        alternatives.distribution = .fillEqually
        alternatives.spacing = 10
        alternatives.addArrangedSubview(photoCode)
        alternatives.addArrangedSubview(pasteLink)
        for control in [photoCode, pasteLink] {
            control.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 16)
            control.configuration?.contentInsets = .init(top: 6, leading: 5, bottom: 6, trailing: 5)
            control.titleLabel?.adjustsFontSizeToFitWidth = true
            control.titleLabel?.minimumScaleFactor = 0.85
        }
        pasteLink.accessibilityLabel = tr("粘贴配对链接")
        pasteLink.addAction(UIAction { [weak self] _ in
            guard let self, self.relay == nil else { return }
            self.cancelImage()
            // Read once, only after the user has explicitly tapped Paste.
            self.pair(UIPasteboard.general.string ?? "")
        }, for: .touchUpInside)
        connectSaved.addAction(UIAction { [weak self] _ in self?.reconnect(manual: true) }, for: .touchUpInside)
        loginHelp.addAction(UIAction { [weak self] _ in self?.remoteLoginGuide() }, for: .touchUpInside)
        exitLock.addAction(UIAction { [weak self] _ in self?.disconnect(tr("已停止连接。")) }, for: .touchUpInside)
        cancelRetry.addAction(UIAction { [weak self] _ in self?.disconnect(tr("已取消重连。")) }, for: .touchUpInside)
        forget.addAction(UIAction { [weak self] _ in self?.confirmForget() }, for: .touchUpInside)
        forget.configuration?.baseForegroundColor = coral
        landing.axis = .vertical
        landing.alignment = .fill
        landing.spacing = 12
        for v in [image, heading, savedHost, info, connectSaved, cancelRetry, loginHelp, exitLock, scan, alternatives, forget, guide, privacyText] as [UIView] {
            landing.addArrangedSubview(v)
        }
        landing.setCustomSpacing(32, after: image)
        landing.setCustomSpacing(36, after: info)
        landing.setCustomSpacing(12, after: alternatives)
        guide.heightAnchor.constraint(greaterThanOrEqualToConstant:46).isActive=true
        landing.setCustomSpacing(22, after: loginHelp)
        for action in [connectSaved, cancelRetry, loginHelp, exitLock, scan, pasteLink, photoCode, forget] {
            action.configuration?.background.cornerRadius = 17
            action.configuration?.cornerStyle = .fixed
            let height = action.heightAnchor.constraint(equalToConstant: 56)
            height.priority = .defaultHigh
            height.isActive = true
        }
        home.addSubview(landing)
    }

    private func toggleOptions() {
        cancelImage()
        expanded.toggle()
        let animate = !UIAccessibility.isReduceMotionEnabled
        UIView.transition(with: home, duration: animate ? 0.18 : 0, options: [.transitionCrossDissolve, .beginFromCurrentState]) {
            self.refreshHost()
            self.view.layoutIfNeeded()
        }
    }

    private func refreshHost() {
        do {
            let device = try store.read()
            hasSavedHost = device != nil
            savedHost.text = device.map { tr("已配对  ·  ") + $0.name }
            if hasSavedHost && info.text == intro { guideMessage(info,tr("主机在线时即可连接。")) }
        } catch {
            guideMessage(info,tr("请解锁手机后再试。"))
            hasSavedHost = false
        }
        let pending = relay != nil && !framesReceived
        let retrying = retryTicket != nil || pending
        guide.isHidden = retrying
        language.isHidden = retrying || desktop != nil
        cancelRetry.configuration?.title = pending ? tr("取消连接") : tr("取消重连")
        if !hasSavedHost || retrying { expanded = false }
        more.isHidden = !hasSavedHost || retrying
        more.configuration?.image = UIImage(systemName: expanded ? "xmark" : "ellipsis")
        more.accessibilityLabel = expanded ? tr("收起选项") : tr("更多选项")
        heading.text = macLock == nil ? tr("连接你的 Mac") : tr("Mac 已锁屏")
        loginHelp.isHidden = !hasSavedHost || pending
        loginHelp.configuration?.title = desktopGrant?.fresh() == true ? tr("在 App 内登录 Mac") :
            (macLock?.sharing == false ? tr("查看屏幕共享设置") : tr("远程登录"))
        exitLock.isHidden = macLock == nil
        savedHost.isHidden = !hasSavedHost
        connectSaved.configuration?.title = macLock == nil ? tr("连接 Mac") : tr("检查并重连")
        connectSaved.isHidden = !hasSavedHost || retrying
        forget.isHidden = !expanded
        cancelRetry.isHidden = !retrying
        scan.isHidden = pending || (hasSavedHost && !expanded)
        alternatives.isHidden = scan.isHidden
        scan.configuration?.title = hasSavedHost ? tr("扫码更换 Mac") : tr("扫码配对")
        scan.configuration?.baseBackgroundColor = hasSavedHost ? panel : mint
        scan.configuration?.baseForegroundColor = hasSavedHost ? .white : .black
        view.setNeedsLayout()
    }

    private func remoteLoginGuide() {
        guard !inactive, relay == nil, presentedViewController == nil, let saved = try? store.read() else { return }
        if retryTicket != nil { disconnect(tr("已暂停自动重连。")) }
        cancelImage()
        let target = SavedScreen(saved, lock: macLock)
        if target != nil && (macLock == nil || desktopGrant?.fresh() == false) {
            connect(saved,once:true,loginRequested:true)
            return
        }
        let embedded = desktopGrant.flatMap { $0.fresh() && $0.matches(saved) ? $0 : nil }
        var message: String
        if target == nil {
            message=tr("内置登录仅适用于 Tailscale 域名模式。使用 IP 直连或同一网络时，请先在 Mac 上解锁。")
        } else if macLock?.sharing == false {
            message=tr("在 Mac 的「系统设置 → 通用 → 共享」打开屏幕共享，访问范围仅选择自己的账户。")
        } else if macLock?.sharing == nil {
            message=tr("请点「检查并重连」重新获取 Mac 锁屏状态。")
        } else if macLock?.peer == nil {
            message=tr("请将 Mac 主机更新至 0.4.2 或更新版本，再点「检查并重连」。")
        } else if embedded == nil {
            message=tr("请先通过「检查并重连」确认已配对的 Mac。")
        } else {
            message=tr("请确认这是你自己的 Mac。选择当前桌面，解锁后自动切回高清。断开共享可能使 Mac 重新锁屏。")
        }
        if let target {message+="\n\n"+target.host}
        let sheet = UIAlertController(title: tr("远程登录 Mac"), message: message, preferredStyle: .alert)
        sheet.addAction(guideAction(target==nil || macLock?.sharing != true ? "sharing":"login"))
        if let embedded {
            sheet.addAction(UIAlertAction(title: tr("在 App 内登录 Mac"), style: .default) { [weak self] _ in
                self?.presentDesktop(embedded)
            })
        }
        if let target {
            if macLock?.sharing == true && UIApplication.shared.canOpenURL(target.url) {
                sheet.addAction(UIAlertAction(title: tr("使用已安装的 Screens 5"), style: .default) { [weak self] _ in
                    self?.openScreens(target)
                })
            }
            sheet.addAction(UIAlertAction(title: tr("复制已配对地址"), style: .default) { [weak self] _ in
                guard let self, self.currentScreen == target, !self.inactive else { return }
                UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: target.host]],
                    options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(90)])
                self.guideMessage(self.info,tr("地址已复制，90 秒后过期。"))
                self.view.setNeedsLayout()
            })
        }
        sheet.addAction(UIAlertAction(title: tr("返回"), style: .cancel))
        present(sheet, animated: true)
    }

    private func presentDesktop(_ grant: DesktopGrant) {
        guard !inactive, desktop == nil, relay == nil, grant == desktopGrant,
              macLock?.tailnet == true, macLock?.sharing == true,
              let device=try? store.read(), grant.matches(device) else { return }
        guard grant.fresh() else { reconnect(manual:true,once:true); return }
        desktopGrant=nil
        allowReconnect = false
        loginReturn = LoginReturn()
        let viewer = DesktopViewer(grant: grant, transport: DesktopTCP(identity:device))
        viewer.onGuide = { [weak self] topic in self?.showGuide(target:topic) }
        desktop = viewer
        updateOrientation()
        viewer.frame = view.bounds
        viewer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(viewer, belowSubview: privacy)
        home.isHidden = true
        viewer.start(resume: { [weak self, weak viewer] in
            guard let self, let viewer, self.desktop === viewer, !self.inactive,
                  let saved = try? self.store.read(), grant.matches(saved) else {
                viewer?.stop(tr("设备状态已变化，请重新连接。"))
                return
            }
            self.connect(saved, once: true)
            let timeout = DispatchWorkItem { [weak self] in
                guard let self,self.desktop?.state == .checking else {return}
                self.disconnect(tr("高清连接超时，已关闭登录会话。请重新连接。"))
            }
            self.checkTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 14, execute: timeout)
        }, closed: { [weak self, weak viewer] reason in
            guard let self, self.desktop === viewer else { return }
            self.disconnect(reason)
        })
    }

    private func restoreLogin(_ message: String) {
        guard let desktop, desktop.state == .checking else { return }
        checkTimeout?.cancel()
        checkTimeout = nil
        allowReconnect = false
        clearPlayer(message)
        home.isHidden = true
        desktop.returnToDesktop(message)
    }

    private func closeDesktop() {
        checkTimeout?.cancel()
        checkTimeout = nil
        desktop?.stop(tr("会话已关闭。"), notify: false)
        desktop = nil
        desktopGrant = nil
        if relay == nil { home.isHidden = false; updateOrientation() }
    }

    private var currentScreen: SavedScreen? {
        guard let saved = try? store.read() else { return nil }
        return SavedScreen(saved, lock: macLock)
    }

    private func openScreens(_ target: SavedScreen) {
        guard !inactive, relay == nil, macLock?.sharing != false, currentScreen == target else { return }
        loginReturn.begin(target)
        UIApplication.shared.open(target.url, options: [:]) { [weak self] opened in
            guard let self else { return }
            self.loginReturn.didOpen(opened)
            if !opened {
                self.guideMessage(self.info,tr("请点「检查并重连」，使用内置登录。"),topic:"login")
                self.view.setNeedsLayout()
            } else if !self.inactive {
                self.checkAfterLogin()
            }
        }
    }

    private func checkAfterLogin() {
        guard !inactive, relay == nil, loginReturn.consume(currentScreen) else { return }
        reconnect(manual: true, once: true)
    }

    private func confirmForget() {
        disconnect(tr("已取消自动连接。"))
        let alert = UIAlertController(title: tr("忘记此 Mac？"),
            message: tr("会从本机钥匙串中移除配对。再次连接需要重新扫码。"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: tr("取消"), style: .cancel))
        alert.addAction(UIAlertAction(title: tr("忘记此 Mac"), style: .destructive) { [weak self] _ in
            guard let self else { return }
            do {
                try store.forget()
                guideMessage(info,tr("配对已移除。请扫描 Mac 上的新二维码。"))
                refreshHost()
            } catch {
                guideMessage(info,tr("暂时无法修改钥匙串，请解锁后再试。"))
            }
        })
        present(alert, animated: true)
    }

    private func reconnect(manual: Bool, once: Bool = false) {
        guard !inactive, relay == nil else { return }
        retryTicket?.cancel()
        retryTicket = nil
        if manual { retries = 0 }
        guard let saved = try? store.read() else {
            disconnect(tr("未能读取已配对设备，请解锁手机后再试。"))
            return
        }
        connect(saved, once: once || macLock != nil)
    }

    private func retry(_ reason: String) {
        guard allowReconnect, !inactive, relay == nil else { return }
        let waits = [1, 2, 4, 8, 15]
        guard retries < waits.count else {
            disconnect(tr("未能连接，请确认主机在线，再点连接。"))
            return
        }
        let seconds = waits[retries]
        retries += 1
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.allowReconnect, self.retryTicket != nil else { return }
            self.retryTicket = nil
            self.reconnect(manual: false)
        }
        retryTicket = item
        guideMessage(info,reason+" "+String(format:tr("%d 秒后重连（%d/%d）。"),seconds,retries,waits.count),topic:GuideRoute.topic(reason) ?? "offline")
        refreshHost()
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds), execute: item)
    }

    private func buildPlayer() {
        surface.display.videoGravity = .resizeAspect
        stage.backgroundColor = .black
        for v in [surface, hotspot, head, tools, talk, meter, tip, operate, voiceMode, notice] as [UIView] { stage.addSubview(v) }
        hotspot.isHidden = true
        hotspot.isUserInteractionEnabled = false
        hotspot.layer.cornerRadius = 11.5
        hotspot.layer.borderColor = mint.cgColor
        hotspot.layer.borderWidth = 2
        hotspot.layer.shadowColor = UIColor.black.cgColor
        hotspot.layer.shadowRadius = 2
        hotspot.layer.shadowOffset = .zero
        hotspot.layer.shadowOpacity = 0.95
        let dot = UIView(frame: CGRect(x: 9, y: 9, width: 5, height: 5))
        dot.backgroundColor = mint
        dot.layer.cornerRadius = 2.5
        hotspot.addSubview(dot)
        buildOffline()
        notice.isHidden = true
        notice.accessibilityIdentifier = "skydive.result"
        notice.textAlignment = .center
        notice.backgroundColor = panel
        notice.layer.cornerRadius = 14
        notice.clipsToBounds = true
        notice.numberOfLines = 5
        skydive.isHidden = true
        skydive.accessibilityLabel = tr("Skydive 操作")
        skydive.showsMenuAsPrimaryAction = true
        skydive.configuration?.baseForegroundColor = mint
        skydive.configuration?.imagePlacement = .trailing
        skydive.configuration?.imagePadding = 5
        skydive.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 11, weight: .semibold)
        skydive.setContentCompressionResistancePriority(.required, for: .horizontal)
        head.alignment = .fill
        head.spacing = 10
        head.layer.cornerRadius = 16
        head.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        head.isLayoutMarginsRelativeArrangement = true
        head.layoutMargins = UIEdgeInsets(top: 1, left: 14, bottom: 1, right: 2)
        disconnectButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 76).isActive = true
        badge.numberOfLines = 1
        fps.numberOfLines = 1
        fps.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        fps.textAlignment = .right
        fps.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        disconnectButton.tintColor = coral
        disconnectButton.configuration?.baseForegroundColor = coral
        [skydive, badge, fps, disconnectButton].forEach(head.addArrangedSubview)
        disconnectButton.addAction(UIAction { [weak self] _ in
            guard let self else {return}
            if let desktop=self.desktop { desktop.requestDisconnect() }
            else { self.disconnect(tr("手机已断开。请在 Mac 确认 Skydive 已停止监听。")) }
        }, for: .touchUpInside)
        for b in [rotate, magnify, fit] { tools.addArrangedSubview(b) }
        tools.spacing = 7
        tools.distribution = .fillEqually
        rotate.accessibilityLabel = tr("切换横竖屏")
        rotate.addAction(UIAction { [weak self] _ in self?.turn() }, for: .touchUpInside)
        magnify.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            update(Crop(x: crop.x, y: crop.y, zoom: crop.zoom < 2 ? 2 : 4))
            showControls()
        }, for: .touchUpInside)
        fit.addAction(UIAction { [weak self] _ in self?.update(.full); self?.showControls() }, for: .touchUpInside)
        talk.accessibilityIdentifier = "voice.microphone"
        talk.addTarget(self, action: #selector(talkDown), for: .touchDown)
        talk.addTarget(self, action: #selector(talkUp), for: .touchUpInside)
        talk.addTarget(self, action: #selector(talkCancelled), for: [.touchUpOutside,.touchCancel,.touchDragExit])
        talk.isExclusiveTouch = true
        voiceMode.accessibilityIdentifier = "voice.mode"
        voiceMode.accessibilityHint = tr("切换按键语音和实时语音")
        voiceMode.isHidden = true
        voiceMode.addAction(UIAction { [weak self] _ in
            guard let self, self.framesReceived, !self.inactive, self.canGoLive else { return }
            self.stopSpeaking()
            self.liveMode.toggle()
            self.updateTalk()
            self.showControls()
            UIAccessibility.post(notification:.announcement,argument:self.liveMode ? tr("实时语音") : tr("按键语音"))
        }, for: .touchUpInside)
        operate.addAction(UIAction { [weak self] _ in
            guard let self, self.framesReceived, !self.held else { return }
            guard self.controlling || self.clickAllowed else {
                self.showNotice(tr("鼠标控制未启用。请在 Mac 主机设置中允许已配对手机操控鼠标。"), color: coral)
                return
            }
            guard self.controlling || self.pointerAllowed else {
                self.showNotice(tr("请更新 Mac 主机以使用虚拟鼠标。"), color: coral)
                return
            }
            self.setControl(!self.controlling)
            if self.controlling {
                self.hideControls()
                self.showNotice(tr("单指移动指针，轻点单击，长按拖动。双指平移或缩放。"), color: mint)
            } else { self.showControls() }
        }, for: .touchUpInside)
        meter.progressTintColor = mint
        meter.trackTintColor = panel
        tip.textAlignment = .center
        tip.numberOfLines = 2
        enableGestures()
    }

    private func buildOffline() {
        offline.backgroundColor = UIColor.black.withAlphaComponent(0.52)
        offline.isHidden = true
        stage.addSubview(offline)
        let title = label(tr("连接已断开"), 20, .white, .bold)
        title.textAlignment = .center
        retryReason.textAlignment = .center
        retryReason.numberOfLines = 4
        let homeButton = button(tr("返回首页"), "house")
        let card = UIStackView(arrangedSubviews: [title, retryReason, retryButton, homeButton])
        card.axis = .vertical
        card.spacing = 12
        card.backgroundColor = panel
        card.layer.cornerRadius = 20
        card.isLayoutMarginsRelativeArrangement = true
        card.layoutMargins = UIEdgeInsets(top: 20, left: 18, bottom: 16, right: 18)
        card.translatesAutoresizingMaskIntoConstraints = false
        offline.addSubview(card)
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 300),
            card.centerXAnchor.constraint(equalTo: offline.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: offline.centerYAnchor),
            retryButton.heightAnchor.constraint(equalToConstant: 48),
            homeButton.heightAnchor.constraint(equalToConstant: 44)
        ])
        retryButton.addAction(UIAction { [weak self] _ in self?.reconnect(manual: true) }, for: .touchUpInside)
        homeButton.addAction(UIAction { [weak self] _ in self?.disconnect(tr("已返回首页")) }, for: .touchUpInside)
    }

    private func attachMenu(to connection: Relay) {
        let icons: [SkydiveAction: String] = [
            .open: "macwindow.badge.plus", .listen: "mic", .end: "mic.slash"
        ]
        skydive.menu = UIMenu(children: SkydiveAction.allCases.map { action in
            UIAction(title: action.title, image: UIImage(systemName: icons[action] ?? "macwindow")) {
                [weak self, weak connection] _ in
                guard let self, let connection, self.relay === connection,
                      !self.inactive, !self.skydive.isHidden, !self.awaitingMac, !self.held else { return }
                self.awaitingMac = true
                self.skydive.isEnabled = false
                self.showControls()
                self.showNotice(tr("等待 Mac 确认…"), color: .white)
                connection.request(action)
            }
        })
        connection.skydiveAvailable = { [weak self, weak connection] supported in
            guard let self, let connection, self.relay === connection else { return }
            self.skydive.isHidden = !supported
            self.skydive.isEnabled = supported && !self.awaitingMac && !self.held
        }
        connection.skydiveResult = { [weak self, weak connection] ok, text in
            guard let self, let connection, self.relay === connection else { return }
            self.awaitingMac = false
            self.skydive.isEnabled = !self.skydive.isHidden && !self.held
            self.showNotice(text, color: ok ? mint : coral)
        }
    }

    private func showNotice(_ text: String, color: UIColor) {
        noticeWork?.cancel()
        notice.layer.removeAllAnimations()
        let actionable=color==coral
        guideMessage(notice,text,topic:actionable ? "chatgpt" : nil)
        notice.textColor = color
        notice.alpha = 1
        notice.isHidden = false
        view.setNeedsLayout()
        UIAccessibility.post(notification: .announcement, argument: text)
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.2) {
                self.notice.alpha = 0
            } completion: { [weak self] completed in
                if completed { self?.notice.isHidden = true }
            }
        }
        noticeWork = item
        DispatchQueue.main.asyncAfter(deadline: .now() + (actionable ? 10 : 3.5), execute: item)
    }

    private func enableGestures() {
        let one = UITapGestureRecognizer(target: self, action: #selector(toggle(_:)))
        let twice = UITapGestureRecognizer(target: self, action: #selector(doubleTap))
        twice.numberOfTapsRequired = 2
        twice.isEnabled = !controlling
        zoomGesture = twice
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(dragPointer))
        hold.minimumPressDuration = 0.40
        hold.allowableMovement = 8
        hold.isEnabled = controlling
        holdGesture = hold
        one.require(toFail: twice)
        one.require(toFail: hold)
        let drag = UIPanGestureRecognizer(target: self, action: #selector(pan))
        drag.maximumNumberOfTouches = 1
        let two = UIPanGestureRecognizer(target: self, action: #selector(pan))
        two.minimumNumberOfTouches = 2
        two.maximumNumberOfTouches = 2
        for g in [one, twice, drag, two, hold, UIPinchGestureRecognizer(target: self, action: #selector(pinch))] {
            surface.addGestureRecognizer(g)
        }
    }

    static func desktopFrame(canvas:CGRect,video:CGSize,limit:CGFloat) -> CGRect {
        guard video.width>0, video.height>0, canvas.width>0, canvas.height>0 else {return canvas}
        let bottom=min(canvas.maxY,max(canvas.minY+1,limit))
        let fit=AVMakeRect(aspectRatio:video,insideRect:canvas)
        if fit.maxY<=bottom {return canvas}
        return CGRect(x:canvas.minX,y:canvas.minY,width:canvas.width,
                      height:min(fit.height,bottom-canvas.minY))
            .offsetBy(dx:0,dy:max(0,bottom-canvas.minY-fit.height))
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        privacy.frame = view.bounds
        home.frame = view.bounds
        let width = min(408, view.bounds.width - 56)
        let height = landing.systemLayoutSizeFitting(CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        let insets = view.safeAreaInsets
        let margin = (view.bounds.width - width) / 2
        let toolsWidth:CGFloat=more.isHidden ? 48:96
        brand.frame=CGRect(x:margin,y:insets.top+14,width:width-toolsWidth,height:44)
        language.frame=CGRect(x:view.bounds.width-margin-toolsWidth,y:insets.top+14,width:44,height:44)
        more.frame = CGRect(x: view.bounds.width - margin - 44, y: insets.top + 14, width: 44, height: 44)
        let y = max(insets.top + 84, (view.bounds.height - height)/2 + 26)
        landing.frame = CGRect(x: (view.bounds.width - width)/2, y: y, width: width, height: height)
        home.contentSize = CGSize(width: view.bounds.width, height: y + height + insets.bottom + 20)

        let canvas = view.bounds.size
        let w = turning ? canvas.height : canvas.width
        let h = turning ? canvas.width : canvas.height
        let orientationChanged = wide != (w > h)
        wide = w > h
        stage.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        stage.center = CGPoint(x: canvas.width/2, y: canvas.height/2)
        stage.transform = turning ? CGAffineTransform(rotationAngle: .pi/2) : .identity
        offline.frame = stage.bounds
        let edge = max(16, turning ? max(insets.top,insets.bottom) : max(insets.left,insets.right))
        let top = max(12, turning ? insets.left : insets.top)
        let bottom = h - max(16, turning ? insets.right : insets.bottom)
        head.frame = CGRect(x: edge, y: top, width: w-2*edge, height: 46)
        head.spacing = w < 380 ? 6 : 10
        let noticeWidth = min(w - 2*edge, 420)
        let noticeHeight = notice.sizeThatFits(CGSize(width: noticeWidth-18, height: 100)).height + 20
        notice.frame = CGRect(x: (w-noticeWidth)/2, y: head.frame.maxY + 10,
                              width: noticeWidth, height: max(44, noticeHeight))
        if wide {
            talk.frame = CGRect(x: (w-146)/2, y: bottom-48, width: 146, height: 48)
            let room = talk.frame.minX - edge - 12
            tools.frame = CGRect(x: edge, y: room >= 230 ? bottom-46 : talk.frame.minY-56,
                                 width: room >= 230 ? min(255, room) : min(255, w-2*edge), height: 46)
        } else {
            tools.frame = CGRect(x: edge, y: bottom-156, width: w-2*edge, height: 46)
            talk.frame = CGRect(x: edge, y: bottom-94, width: w-2*edge, height: 58)
        }
        operate.frame = CGRect(x: edge, y: tools.frame.minY-52, width: 116, height: 44)
        voiceMode.frame = CGRect(x: w-edge-134, y: operate.frame.minY, width: 134, height: 44)
        // Reserve space for both the mic and its level meter. Muting does not
        // move the desktop. Preserve the original center when letterboxing fits.
        let frame = Self.desktopFrame(canvas:stage.bounds, video:size,
                                      limit:mode == .off ? h : talk.frame.minY-10)
        surface.frame = frame
        if frozen != nil {
            frozen?.frame = Self.desktopFrame(canvas:stage.bounds, video:size, limit:frozenWithMic ? talk.frame.minY-10 : h)
        }
        if controlling { positionHotspot() }
        tip.frame = CGRect(x: edge, y: bottom-30, width: w-2*edge, height: 32)
        meter.frame = CGRect(x: talk.frame.minX + 14, y: talk.frame.minY - 6, width: talk.frame.width - 28, height: 3)
        tip.isHidden = wide || hiddenHUD
        meter.isHidden = !held
        if orientationChanged && framesReceived {
            endDrag()
            stopSpeaking()
            if wide { hideControls() } else { showControls() }
            updateTalk()
        }
    }

    private func cancelImage() {
        imageSelection = nil
        imageLoading?.cancel()
        imageLoading = nil
        photoCode.isEnabled = true
        photoCode.configuration?.title = tr("从相册识别")
    }

    private func pickScreenshot() {
        guard relay == nil, !inactive, retryTicket == nil, presentedViewController == nil else { return }
        cancelImage()
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true) { [weak self] in
            guard let self, self.relay == nil, !self.inactive,
                  results.count == 1, let item = results.first?.itemProvider else { return }
            let id = UUID()
            self.imageSelection = id
            self.photoCode.isEnabled = false
            self.photoCode.configuration?.title = tr("识别中…")
            // PHPicker grants access to this selection only. The provider owns
            // the temporary URL, so finish local analysis within its callback.
            self.imageLoading = item.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) {
                [weak self] url, error in
                let result: Result<Pairing, PairingImage.Failure> = autoreleasepool {
                    guard error == nil, let url else { return .failure(.unreadable) }
                    return PairingImage.read(url)
                }
                DispatchQueue.main.async {
                    guard let self, self.imageSelection == id else { return }
                    self.cancelImage()
                    guard self.relay == nil, !self.inactive, self.presentedViewController == nil else { return }
                    switch result {
                    case .success(let pair): self.confirm(pair)
                    case .failure(let error):
                        self.guideMessage(self.info,error.message,topic:"pair")
                        self.view.setNeedsLayout()
                    }
                }
            }
        }
    }

    private func guideMessage(_ field:UILabel,_ text:String,topic:String?=nil) {
        let id=ObjectIdentifier(field)
        let key=GuideRoute.topic(text) ?? topic
        if field.gestureRecognizers?.isEmpty != false {
            field.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(openTroubleshooting(_:))))
        }
        guideDestinations[id]=key
        field.isUserInteractionEnabled = key != nil
        field.accessibilityTraits = key == nil ? .staticText : .button
        field.text = key == nil ? text : text+"\n"+tr("查看图文教程")+"  ›"
        if field === info || field === retryReason {field.textColor=key==nil ? .lightGray:mint}
        view.setNeedsLayout()
    }

    @objc private func openTroubleshooting(_ recognizer:UITapGestureRecognizer) {
        guard let label=recognizer.view,let key=guideDestinations[ObjectIdentifier(label)] else {return}
        showGuide(target:key)
    }

    private func guideAction(_ topic:String) -> UIAlertAction {
        UIAlertAction(title:tr("查看图文教程"),style:.default) { [weak self] _ in
            guard let self else {return}
            // UIAlertController dismisses its own actions. Wait for the transition.
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                if let transition=self.presentedViewController?.transitionCoordinator {
                    let registered=transition.animate(alongsideTransition:nil) { [weak self] _ in
                        self?.showGuide(target:topic)
                    }
                    if registered {return}
                }
                self.showGuide(target:topic)
            }
        }
    }

    private func showGuide(target:String?=nil) {
        guard !inactive, relay == nil || target != nil, presentedViewController == nil,
              let pages=try? GuideStep.load(), !pages.isEmpty else {return}
        if retryTicket != nil {
            retryTicket?.cancel()
            retryTicket=nil
            allowReconnect=false
            refreshHost()
        }
        cancelImage()
        endDrag()
        stopSpeaking()
        let sheet=UIHostingController(rootView:SetupGuide(pages:pages,target:target,
            allowPairing:relay==nil && frozen==nil && desktop==nil && macLock==nil) { [weak self] action in
            self?.dismiss(animated:true) { [weak self] in
                if action=="scan" {self?.startScan()} else {self?.pickScreenshot()}
            }
        })
        present(sheet,animated:true)
    }

    private func permissionHelp(_ text:String,topic:String="sound") {
        guard presentedViewController==nil else {return}
        let prompt=UIAlertController(title:tr("打开本机设置"),message:text,preferredStyle:.alert)
        prompt.addAction(UIAlertAction(title:tr("前往设置"),style:.default) { _ in
            UIApplication.shared.open(URL(string:UIApplication.openSettingsURLString)!)
        })
        prompt.addAction(guideAction(GuideRoute.topic(text) ?? topic))
        prompt.addAction(UIAlertAction(title:tr("稍后"),style:.cancel))
        present(prompt,animated:true)
    }

    @objc private func startScan() {
        cancelImage()
        if retryTicket != nil { disconnect(tr("已取消重连。")) }
        guard relay==nil, presentedViewController==nil else {return}
        if AVCaptureDevice.authorizationStatus(for:.video) == .denied {
            permissionHelp(tr("打开「相机」后再扫码。也可以点「从相册识别」选择配对码截图。"),topic:"pair")
            return
        }
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
            guideMessage(info,tr("当前无法扫码，请授权相机或粘贴链接。"))
            return
        }
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced, recognizesMultipleItems: false, isHighlightingEnabled: true)
        scanner.delegate = self
        present(scanner, animated: true) { [weak self] in
            do { try scanner.startScanning() }
            catch {
                scanner.dismiss(animated: true)
                if let self {self.guideMessage(self.info,tr("请允许相机访问，或粘贴配对链接。"),topic:"pair")}
            }
        }
    }

    func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
        guard !scanner.isBeingDismissed else { return }
        for case .barcode(let barcode) in addedItems {
            guard let link = barcode.payloadStringValue, let pairing = Pairing(link) else { continue }
            scanner.stopScanning()
            scanner.dismiss(animated: true) { [weak self] in self?.confirm(pairing) }
            break
        }
    }

    private func pair(_ raw: String) {
        guard let pairing = Pairing(raw) else {
            guideMessage(info,tr("请使用 Mac 生成的完整 HTTPS 配对链接。"))
            return
        }
        confirm(pairing)
    }

    private func confirm(_ pairing: Pairing) {
        guard relay == nil else { return }
        let prompt = hasSavedHost ? tr("配对成功后会替换原来的 Mac。") : tr("配对完成后，设备将保存此 Mac 的连接信息。")
        let alert = UIAlertController(title: tr("确认 Mac 地址"), message: pairing.origin + "\n" + prompt, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: tr("取消"), style: .cancel))
        alert.addAction(UIAlertAction(title: tr("连接"), style: .default) { [weak self] _ in self?.connect(pairing) })
        present(alert, animated: true)
    }

    func connect(_ pairing: Pairing, once: Bool = false, loginRequested: Bool = false) {
        guard relay == nil, desktop == nil || desktop?.state == .checking else { return }
        if desktop == nil { desktopGrant = nil }
        let resumedDevice = pairing.secret == nil ? pairing : nil
        macLock = nil
        loginReturn = LoginReturn()
        cancelImage()
        retryTicket?.cancel()
        retryTicket = nil
        allowReconnect = pairing.secret == nil && !once
        saveFailed = false
        let connection = Relay(surface.display.sampleBufferRenderer)
        if frozen != nil {
            retryButton.isEnabled = false
            guideMessage(retryReason,tr("正在等待 Mac 画面…"))
        }
        connection.ready = { [weak self, weak connection] device, fresh in
            guard let self, let connection, self.relay === connection else { return }
            do {
                if fresh { try self.store.save(device) }
                self.allowReconnect = !once
            } catch {
                self.allowReconnect = false
                self.saveFailed = true
                self.tip.text = tr("钥匙串不可用，本次连接不会保存。")
            }
        }
        connection.feedback = { [weak self, weak connection] f in
            guard let self, let connection, self.relay === connection else { return }
            if !self.framesReceived {
                guard f.frames > 0, self.surface.display.sampleBufferRenderer.status == .rendering else { return }
                if #available(iOS 17.4, *), !self.surface.display.isReadyForDisplay { return }
                self.firstFrameTimeout?.cancel()
                self.firstFrameTimeout = nil
                self.removeFrozen()
                self.home.isHidden = true
                UIApplication.shared.isIdleTimerDisabled = true
            }
            if let desktop = self.desktop, desktop.state == .checking {
                self.checkTimeout?.cancel()
                self.checkTimeout = nil
                desktop.keepReadOnly()
                self.showNotice(tr("高清画面已恢复 · 屏幕共享保持只读"), color: mint)
            }
            // A one-shot lock check ends at the first live frame, even if the
            // screen-sharing session stays open read-only behind the player.
            if once, f.frames > 0, !self.saveFailed { self.allowReconnect = true }
            self.render(f)
        }
        connection.interrupted = { [weak self, weak connection] in
            guard let self, self.relay === connection else { return }
            self.stopSpeaking()
            self.showNotice(tr("语音传输已暂停。请检查网络连接后重新开启麦克风。"), color: coral)
        }
        connection.ended = { [weak self, weak connection] reason in
            guard let self, let connection, self.relay === connection else { return }
            if let desktop=self.desktop, desktop.state == .checking {
                if desktop.canReturn(after:connection.macLock,saved:try? self.store.read()) {
                    self.restoreLogin(tr("Mac 仍处于锁屏，请完成登录再检查。"))
                } else {
                    self.disconnect(tr("已关闭登录会话。")+reason)
                }
            } else if let lock = connection.macLock {
                self.disconnect(reason)
                self.macLock = lock
                if let resumedDevice {
                    self.desktopGrant = DesktopGrant(signed: resumedDevice, saved: try? self.store.read(), lock: lock)
                }
                self.refreshHost()
                if loginRequested {self.remoteLoginGuide()}
            } else if self.allowReconnect && connection.retryable {
                self.interruptedPlayback(reason)
            } else {
                self.disconnect(reason)
            }
        }
        expanded = false
        relay = connection
        attachMenu(to: connection)
        badge.text = tr("连接中")
        fps.text = ""
        tip.text = tr("等待 Mac 画面")
        // Decode underneath the opaque home screen, with the rendering layer mounted.
        stage.isHidden = false
        talk.isEnabled = false
        talk.isHidden = true
        if desktop == nil {
            guideMessage(info,loginRequested ? tr("正在检查 Mac，已解锁时直接进入桌面…") : tr("正在连接 Mac 并载入桌面…"))
            refreshHost()
            let timeout = DispatchWorkItem { [weak self, weak connection] in
                guard let self, let connection, self.relay === connection, !self.framesReceived else { return }
                let message = tr("未收到画面，请检查 Mac 录屏权限和网络。")
                if self.allowReconnect {
                    self.interruptedPlayback(message)
                } else { self.disconnect(message) }
            }
            firstFrameTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 14, execute: timeout)
        }
        view.setNeedsLayout()
        connection.open(pairing)
    }

    private func render(_ f: Feedback) {
        lastFeedback = ProcessInfo.processInfo.systemUptime
        clickAllowed = f.clicks
        pointerAllowed = f.pointer
        if controlling && !pointerAllowed { setControl(false) }
        let first = !framesReceived && f.frames > 0
        framesReceived = f.frames > 0
        if framesReceived {
            if f.frames > 30 { retries = 0 }
            let videoSize = CGSize(width:f.size.0,height:f.size.1)
            if size != videoSize {size=videoSize;view.setNeedsLayout()}
            if controlling { positionHotspot() }
            fps.text = "\(f.size.0)×\(f.size.1)  \(f.fps) fps"
        }
        if mode != f.mode || first {
            stopSpeaking()
            liveMode = false
            mode = f.mode
            view.setNeedsLayout()
            updateTalk()
            if first {
                updateOrientation()
                setNeedsStatusBarAppearanceUpdate()
                if wide { hideControls() } else { showControls() }
            }
        }
        badge.text = held ? (mode == .meter ? tr("测音中") : tr("发送中")) :
            (mode == .off ? tr("仅观看") : mode == .meter ? tr("仅测音") : tr("手机麦克风"))
        badge.textColor = held ? coral : mint
        meter.progress = Float(f.volume)
    }

    private func updateTalk() {
        let visible = mode != .off && framesReceived
        talk.isHidden = !visible
        skydive.isEnabled = !skydive.isHidden && !held && !awaitingMac
        talk.isEnabled = visible
        voiceMode.isHidden = !framesReceived || hiddenHUD || !canGoLive
        voiceMode.configuration?.title = liveMode ? tr("实时语音") : tr("按键语音")
        voiceMode.configuration?.image = UIImage(systemName: liveMode ? "waveform" : "hand.tap")
        voiceMode.configuration?.baseForegroundColor = liveMode ? mint : .white
        var style = talk.configuration!
        style.image = UIImage(systemName: liveMode && held ? "stop.fill" : "mic.fill")
        if !micGranted {
            style.title = tr("启用麦克风")
        } else if liveMode {
            style.title = held ? tr("关闭麦克风") : tr("开启麦克风")
        } else {
            style.title = held ? (mode == .meter ? tr("测音中") : tr("正在说话")) :
                (mode == .meter ? tr("按住测音") : tr("按住说话"))
        }
        style.baseBackgroundColor = held ? coral : (wide ? UIColor(white: 0.06, alpha: 0.48) : mint)
        style.baseForegroundColor = wide && !held ? .white : .black
        style.cornerStyle = wide ? .capsule : .large
        style.background.strokeColor = wide ? UIColor.white.withAlphaComponent(0.38) : nil
        style.background.strokeWidth = wide ? 1 : 0
        talk.configuration = style
        tip.text = mode == .meter ? tr("只显示音量，不会送入 Skydive") :
            (mode == .off ? tr("双击放大，拖动查看局部") : tr("松开即静音，Skydive 监听状态保持不变。"))
        if liveMode { tip.text = held ? tr("麦克风已开启 · 再点一次关闭") : tr("实时语音 · 轻触开启麦克风，再次轻触静音") }
        if saveFailed {guideMessage(tip,tr("钥匙串不可用，本次连接不会保存。"),topic:"pair")}
        else {tip.isUserInteractionEnabled=false}
        meter.isHidden = !held
    }

    @objc private func talkDown() {
        pendingLiveTap = liveMode
        if !liveMode { startSpeaking() }
    }

    @objc private func talkUp() {
        guard liveMode else { stopSpeaking(); return }
        guard pendingLiveTap else { return }
        pendingLiveTap = false
        if held { stopSpeaking() } else { startSpeaking() }
    }

    @objc private func talkCancelled() {
        pendingLiveTap = false
        if !liveMode { stopSpeaking() }
    }

    private func startSpeaking() {
        guard let relay, mode != .off, framesReceived, !inactive, !held else { return }
        if controlling { setControl(false) }
        guard micGranted else {
            if AVAudioApplication.shared.recordPermission == .denied {
                permissionHelp(tr("允许麦克风访问，返回后再操作底部语音按钮。"))
                return
            }
            AVAudioApplication.requestRecordPermission { [weak self] allowed in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.micGranted = allowed
                    self.updateTalk()
                    if !allowed { self.permissionHelp(tr("允许麦克风访问，返回后再操作底部语音按钮。")) }
                }
            }
            return
        }
        noticeWork?.cancel()
        notice.isHidden=true
        hideControls()
        held = true
        press &+= 1
        hideWork?.cancel()
        updateTalk()
        relay.begin(press)
        do { try audio.start(id: press, relay: relay) }
        catch {
            stopSpeaking()
            showNotice(tr("无法打开麦克风，请检查权限或音频设备。"), color: coral)
        }
    }

    private func stopSpeaking() {
        pendingLiveTap = false
        guard held else { return }
        held = false
        relay?.release()
        audio.stop()
        updateTalk()
        if !wide || liveMode { showControls() }
    }

    func suspend() {
        inactive = true
        guard isViewLoaded else { return }
        privacy.isHidden = false
        setControl(false)
        stopSpeaking()
        // A system microphone permission dialog briefly deactivates the app.
        // Only an already hidden, read-only session may survive that dialog.
        if let desktop, desktop.state != .holding { disconnect(tr("App 不在前台，已结束内置登录。")) }
    }

    func background() {
        inactive = true
        if desktop != nil { disconnect(tr("App 不在前台，已结束内置登录。")) }
        desktopGrant = nil
        loginReturn.didLeave()
        cancelImage()
        retryTicket?.cancel()
        retryTicket = nil
        if frozen != nil { disconnect(tr("已暂停连接。")) }
        else if relay != nil { clearPlayer(tr("已停止串流，回到前台后尝试恢复画面。")) }
    }

    func resume() {
        inactive = false
        privacy.isHidden = true
        micGranted = AVAudioApplication.shared.recordPermission == .granted
        checkAfterLogin()
        if frozen != nil { return }
        if relay != nil {
            updateTalk()
        } else if allowReconnect && retryTicket == nil {
            retry(tr("正在恢复观看。"))
        } else {
            refreshHost()
        }
    }

    func disconnect(_ reason: String) {
        closeDesktop()
        macLock = nil
        loginReturn = LoginReturn()
        allowReconnect = false
        retries = 0
        retryTicket?.cancel()
        retryTicket = nil
        clearPlayer(reason)
        refreshHost()
    }

    private func interruptedPlayback(_ reason: String) {
        guard !inactive, framesReceived || frozen != nil else {
            clearPlayer(reason)
            retry(reason)
            return
        }
        setControl(false)
        stopSpeaking()
        closeDesktop()
        relay?.close()
        relay = nil
        allowReconnect = false
        firstFrameTimeout?.cancel()
        hideWork?.cancel()
        cropWork?.cancel()
        noticeWork?.cancel()
        clickAllowed = false
        pointerAllowed = false
        liveMode = false
        awaitingMac = false
        skydive.menu = nil
        skydive.isHidden = true
        if frozen == nil { frozenWithMic=mode != .off }
        framesReceived = false
        mode = .off
        crop = .full
        magnify.configuration?.title = "2×"
        for item in [head, tools, tip, talk, operate, voiceMode, notice, meter] as [UIView] { item.isHidden = true }
        if frozen == nil {
            frozen = surface
        } else {
            surface.display.sampleBufferRenderer.flush(removingDisplayedImage: true)
            surface.removeFromSuperview()
        }
        // Decode the next attempt below the last frame. Never copy the desktop to disk.
        surface = VideoSurface()
        surface.display.videoGravity = .resizeAspect
        stage.insertSubview(surface, at: 0)
        enableGestures()
        offline.isHidden = false
        retryButton.isEnabled = true
        guideMessage(retryReason,reason,topic:"offline")
        UIApplication.shared.isIdleTimerDisabled = false
        view.setNeedsLayout()
    }

    private func removeFrozen() {
        frozen?.display.sampleBufferRenderer.flush(removingDisplayedImage: true)
        frozen?.removeFromSuperview()
        frozen = nil
        frozenWithMic=false
        offline.isHidden = true
    }

    private func clearPlayer(_ reason: String) {
        guideMessage(info,reason)
        guard relay != nil || frozen != nil else { return }
        removeFrozen()
        setControl(false)
        stopSpeaking()
        let connection = relay
        relay = nil
        connection?.close()
        cropWork?.cancel()
        hideWork?.cancel()
        firstFrameTimeout?.cancel()
        firstFrameTimeout = nil
        stage.isHidden = true
        clickAllowed = false
        pointerAllowed = false
        liveMode = false
        noticeWork?.cancel()
        notice.isHidden = true
        skydive.isHidden = true
        skydive.menu = nil
        awaitingMac = false
        // Give each session its own renderer. A late frame or delayed flush
        // from the previous socket must never appear on the next connection.
        surface.display.sampleBufferRenderer.flush(removingDisplayedImage: true)
        surface.removeFromSuperview()
        surface = VideoSurface()
        surface.display.videoGravity = .resizeAspect
        stage.insertSubview(surface, at: 0)
        enableGestures()
        home.isHidden = false
        turning = false
        crop = .full
        magnify.configuration?.title = "2×"
        mode = .off
        framesReceived = false
        hiddenHUD = false
        updateOrientation()
        if saveFailed { guideMessage(info,tr("此次配对未保存。请再次扫描 Mac 上的二维码。")) }
        view.setNeedsLayout()
        UIApplication.shared.isIdleTimerDisabled = false
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        turning = false
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            guard let self, self.framesReceived else { return }
            if self.wide { self.hideControls() } else { self.showControls() }
        }
    }

    private func turn() {
        turning.toggle()
        view.setNeedsLayout()
        UIView.animate(withDuration: 0.22) { self.view.layoutIfNeeded() }
    }

    private func hideControls() {
        guard framesReceived, !held || liveMode else { return }
        hideWork?.cancel()
        hiddenHUD = true
        voiceMode.isHidden = true
        operate.isHidden = !controlling
        talk.layer.removeAllAnimations()
        talk.alpha = 1
        talk.isHidden = mode == .off
        let items: [UIView] = [head, tools, tip]
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.18,
                       delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
            items.forEach { $0.alpha = 0 }
        } completion: { [weak self] _ in
            guard self?.hiddenHUD == true else { return }
            items.forEach { $0.isHidden = true }
        }
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    private func showControls() {
        guard relay != nil else { return }
        hiddenHUD = false
        voiceMode.isHidden = !canGoLive || !framesReceived
        operate.isHidden = false
        head.isHidden = false
        tools.isHidden = false
        tip.isHidden = wide
        talk.isHidden = mode == .off || !framesReceived
        let items: [UIView] = [head, tools, talk, tip]
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.18,
                       delay: 0, options: [.beginFromCurrentState, .curveEaseOut, .allowUserInteraction]) {
            items.forEach { $0.alpha = 1 }
        }
        hideWork?.cancel()
        if (wide || held) && (!held || liveMode) {
            let item = DispatchWorkItem { [weak self] in self?.hideControls() }
            hideWork = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.7, execute: item)
        }
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    private func setControl(_ enabled: Bool) {
        endDrag()
        controlling = enabled
        holdGesture?.isEnabled = enabled
        zoomGesture?.isEnabled = !enabled
        hotspot.isHidden = !enabled
        if enabled {
            cursor = CGPoint(x: 0.5, y: 0.5)
            positionHotspot()
        }
        operate.configuration?.title = enabled ? tr("退出操控") : tr("操控")
        operate.configuration?.baseBackgroundColor = enabled ? mint : panel
        operate.configuration?.baseForegroundColor = enabled ? .black : .white
        operate.isHidden = hiddenHUD && !enabled
    }

    private var canPoint: Bool {
        controlling && pointerAllowed && framesReceived && !inactive && !held && !picture.isEmpty &&
            ProcessInfo.processInfo.systemUptime - lastFeedback < 0.30
    }

    private func positionHotspot() {
        let r = picture
        hotspot.center = surface.convert(CGPoint(x:r.minX + cursor.x*r.width,
                                                y:r.minY + cursor.y*r.height),to:stage)
    }

    private func moveCursor(dx: CGFloat, dy: CGFloat, final: Bool = false) {
        guard canPoint else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = max(8, (now - lastMotion) * 1000)
        lastMotion = now
        // Match the Android pad: fine control at low speed, wide strokes at high speed.
        let gain = 0.65 + min(1.85, hypot(dx, dy) * 1.3 / elapsed)
        cursor.x = min(1, max(0, cursor.x + dx * gain / picture.width))
        cursor.y = min(1, max(0, cursor.y + dy * gain / picture.height))
        positionHotspot()
        guard final || now - lastPointerSent >= 1.0 / 60 else { return }
        lastPointerSent = now
        relay?.pointer(dragHeartbeat == nil ? .move : .drag, at: cursor)
    }

    @objc private func keepDragging(_ timer: Timer) {
        guard timer === dragHeartbeat else { timer.invalidate(); return }
        let now = ProcessInfo.processInfo.systemUptime
        guard canPoint, now - lastPointerSent < 0.35 else { endDrag(); return }
        guard now - lastPointerSent >= 0.05 else { return }
        lastPointerSent = now
        relay?.pointer(.drag, at: cursor)
    }

    private func endDrag(commit: Bool = false) {
        guard let timer = dragHeartbeat else { return }
        timer.invalidate()
        dragHeartbeat = nil
        hotspot.transform = .identity
        hotspot.layer.borderColor = mint.cgColor
        relay?.pointer(commit && canPoint ? .up : .cancel, at: cursor)
    }

    @objc private func dragPointer(_ gesture: UILongPressGestureRecognizer) {
        guard canPoint, gesture.numberOfTouches <= 1 else { endDrag(); return }
        let current = gesture.location(in: surface)
        switch gesture.state {
        case .began:
            lastDragPoint = current
            lastPointerSent = ProcessInfo.processInfo.systemUptime
            lastMotion = lastPointerSent
            relay?.pointer(.down, at: cursor)
            hotspot.layer.borderColor = coral.cgColor
            hotspot.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            let timer = Timer(timeInterval: 0.14, target: self, selector: #selector(keepDragging), userInfo: nil, repeats: true)
            dragHeartbeat = timer
            RunLoop.main.add(timer, forMode: .common)
        case .changed:
            guard dragHeartbeat != nil else { return }
            moveCursor(dx: current.x - lastDragPoint.x, dy: current.y - lastDragPoint.y)
            lastDragPoint = current
        case .ended:
            endDrag(commit: true)
        default:
            endDrag()
        }
    }

    @objc private func toggle(_ tap: UITapGestureRecognizer) {
        guard framesReceived, !inactive, !held || liveMode else { return }
        if canPoint && picture.contains(tap.location(in: surface)) {
            relay?.pointer(.click, at: cursor)
        } else if hiddenHUD { showControls() } else { hideControls() }
    }

    private var picture: CGRect { AVMakeRect(aspectRatio: size, insideRect: surface.bounds) }

    private func focus(_ position: CGPoint, start: Crop, zoom: Double) -> Crop {
        let r = picture
        let dx = (position.x - r.midX) / r.width
        let dy = (position.y - r.midY) / r.height
        let delta = 1 / start.zoom - 1 / max(1, min(4, zoom))
        return Crop(x: start.x + dx * delta, y: start.y + dy * delta, zoom: zoom)
    }

    @objc private func doubleTap(_ tap: UITapGestureRecognizer) {
        let p = tap.location(in: surface)
        guard !controlling, !inactive, framesReceived, picture.contains(p) else { return }
        update(crop.zoom > 1 ? .full : focus(p, start: crop, zoom: 2))
    }

    @objc private func pinch(_ gesture: UIPinchGestureRecognizer) {
        guard framesReceived, !inactive, gesture.numberOfTouches == 2, !picture.isEmpty else { return }
        if gesture.state == .began { endDrag(); startCrop = crop }
        update(focus(gesture.location(in: surface), start: startCrop, zoom: startCrop.zoom * gesture.scale))
    }

    @objc private func pan(_ gesture: UIPanGestureRecognizer) {
        guard framesReceived, !inactive, !picture.isEmpty,
              gesture.state != .cancelled, gesture.state != .failed else { return }
        let d = gesture.translation(in: surface)
        if controlling && gesture.maximumNumberOfTouches == 1 {
            gesture.setTranslation(.zero, in: surface)
            guard canPoint && dragHeartbeat == nil else { return }
            if gesture.state == .began { lastMotion = 0 }
            moveCursor(dx: d.x, dy: d.y, final: gesture.state == .ended)
            return
        }
        if gesture.state == .began { endDrag(); startCrop = crop }
        guard startCrop.zoom > 1 else { return }
        update(Crop(x: startCrop.x - d.x / picture.width / startCrop.zoom,
                    y: startCrop.y - d.y / picture.height / startCrop.zoom, zoom: startCrop.zoom))
    }

    private func update(_ next: Crop) {
        endDrag()
        // Preserve the same desktop target while changing the visible crop.
        if controlling {
            let x = crop.x + (cursor.x - 0.5) / crop.zoom
            let y = crop.y + (cursor.y - 0.5) / crop.zoom
            cursor.x = max(0, min(1, (x - next.x) * next.zoom + 0.5))
            cursor.y = max(0, min(1, (y - next.y) * next.zoom + 0.5))
            positionHotspot()
        }
        crop = next
        magnify.configuration?.title = crop.zoom < 2 ? "2×" : "4×"
        cropWork?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.lastSent = ProcessInfo.processInfo.systemUptime
            self.relay?.view(self.crop)
        }
        cropWork = item
        let wait = max(0, lastSent + 0.11 - ProcessInfo.processInfo.systemUptime)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: item)
    }
}
