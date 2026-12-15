import UIKit
import WebKit

private final class ViewerWebView: WKWebView {
    // Do not expose copy, cut, paste or the system sharing menu.
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool { false }
}

@MainActor
private final class ViewerMessages: NSObject, WKScriptMessageHandler {
    weak var target: DesktopViewer?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let target, target.accepts(message) else { return }
        guard let text = message.body as? String else {
            target.stop(tr("登录组件通信异常。"))
            return
        }
        target.receive(text)
    }
}

/// A bundled, nonpersistent noVNC document. The bridge carries RFB bytes
/// and a fixed set of status events, never a URL, username or login form.
@MainActor
final class DesktopViewer: UIView, WKNavigationDelegate, WKUIDelegate {
    enum State { case idle, loading, connecting, negotiating, desktop, checking, holding, closed }
    private(set) var state = State.idle
    private let transport: DesktopTransport
    private let grant: DesktopGrant
    private var web: WKWebView?
    private let banner = UILabel()
    var onGuide:((String)->Void)?
    private let mainOrigin = URL(string: "https://skydive.invalid/")!
    private var allowedInitialLoad = false
    private var timeout: DispatchWorkItem?
    private var readPending = false
    private var startedReading = false
    private var inFlight = 0
    private var closeHandler: ((String) -> Void)?
    private var resumeHandler: (() -> Void)?
    private let title = UILabel()
    private let switchHD = UIButton(type:.system)
    private weak var warning:UIAlertController?

    init(grant: DesktopGrant, transport: DesktopTransport) {
        self.grant = grant
        self.transport = transport
        super.init(frame: .zero)
        backgroundColor = .black
        title.text = tr("实验性登录 · ") + grant.screen.host
        title.font = .systemFont(ofSize: 14, weight: .semibold)
        title.textColor = .white
        title.lineBreakMode = .byTruncatingMiddle

        let close = UIButton(type: .system)
        switchHD.setTitle(tr("切回高清"),for:.normal)
        switchHD.isHidden=true
        switchHD.addAction(UIAction { [weak self] _ in self?.send("check") },for:.touchUpInside)
        switchHD.widthAnchor.constraint(equalToConstant:78).isActive=true
        close.setTitle(tr("断开"), for: .normal)
        close.tintColor = UIColor(red: 1, green: 0.58, blue: 0.49, alpha: 1)
        close.addAction(UIAction { [weak self] _ in self?.requestDisconnect() }, for: .touchUpInside)
        close.widthAnchor.constraint(equalToConstant: 56).isActive = true
        let header = UIStackView(arrangedSubviews: [title, switchHD, close])
        header.spacing = 8

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.dataDetectorTypes = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.inactiveSchedulingPolicy = .none
        let listener = ViewerMessages()
        listener.target = self
        config.userContentController.add(listener, name: "skydive")

        let page = ViewerWebView(frame: .zero, configuration: config)
        self.web = page
        page.navigationDelegate = self
        page.uiDelegate = self
        page.isInspectable = false
        page.allowsBackForwardNavigationGestures = false
        page.allowsLinkPreview = false
        page.scrollView.contentInsetAdjustmentBehavior = .never
        page.isOpaque = false
        page.backgroundColor = .black
        page.inputAssistantItem.leadingBarButtonGroups = []
        page.inputAssistantItem.trailingBarButtonGroups = []

        banner.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(openGuide)))
        banner.textColor = .white
        banner.numberOfLines = 0
        banner.font = .systemFont(ofSize: 13)
        banner.text = tr("解锁后自动切回高清。断开或切到后台可能使 Mac 重新锁屏。")
        for child in [header, banner, page] as [UIView] {
            child.translatesAutoresizingMaskIntoConstraints = false
            addSubview(child)
        }
        let safe = safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: safe.topAnchor),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -8),
            header.heightAnchor.constraint(equalToConstant: 44),
            banner.topAnchor.constraint(equalTo: header.bottomAnchor),
            banner.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            page.topAnchor.constraint(equalTo: banner.bottomAnchor, constant: 5),
            page.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: keyboardLayoutGuide.topAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    func start(resume: @escaping () -> Void, closed: @escaping (String) -> Void) {
        guard state == .idle, let web else { return }
        closeHandler = closed
        resumeHandler = resume
        state = .loading
        guard let file = Bundle.main.url(forResource: "Viewer", withExtension: "html"),
              let html = try? String(contentsOf: file, encoding: .utf8),
              html.contains("default-src 'none'"), html.contains("connect-src 'none'"),
              html.contains("script-src 'sha256-"), html.contains("form-action 'none'"),
              html.contains("frame-src 'none'") else {
            stop(tr("缺少离线登录组件，请重新构建应用。"))
            return
        }
        deadline(12, tr("离线登录组件启动超时。"))
        web.loadHTMLString(html, baseURL: mainOrigin)
    }

    private func deadline(_ seconds: Int, _ reason: String) {
        timeout?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.stop(reason) }
        timeout = item
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds), execute: item)
    }

    fileprivate func accepts(_ message: WKScriptMessage) -> Bool {
        let origin = message.frameInfo.securityOrigin
        return state != .closed && message.name == "skydive" && message.webView === web
            && message.frameInfo.isMainFrame && origin.protocol == "https"
            && origin.host == mainOrigin.host && [0, 443].contains(origin.port)
    }

    fileprivate func receive(_ text: String) {
        guard state != .closed else { return }
        switch text {
        case "ready" where state == .loading:
            send(AppLanguage.english ? "language:en" : "language:zh")
            state = .connecting
            web?.evaluateJavaScript("window.isSecureContext && !!window.crypto?.subtle && !!window.SkyVNC") {
                [weak self] value, error in
                guard let self, self.state == .connecting else { return }
                guard error == nil, value as? Bool == true else {
                    self.stop(tr("离线登录组件无法使用安全加密环境。"))
                    return
                }
                self.connect()
            }
        case "next" where canTransfer:
            if !startedReading {startedReading=true}
            else if inFlight>0 {inFlight-=1}
            else {stop(tr("登录组件读取异常。"));return}
            pump()
        case "authenticated" where state == .negotiating:
            deadline(300,tr("登录会话已过期，请重新检查 Mac。"))
            state = .desktop
            pump()
            banner.text = tr("完成 Mac 登录后，画面将自动切回高清。")
            switchHD.isHidden=false
        case "resume" where state == .desktop:
            state = .checking
            banner.isUserInteractionEnabled=false
            banner.accessibilityTraits = .staticText
            banner.textColor = .white
            dismissWarning()
            switchHD.isEnabled=false
            banner.text = tr("正在检查 Mac 锁屏状态…")
            resumeHandler?()
        case "unsupported":
            stop(tr("Mac 屏幕共享未提供兼容的账户认证方式。请检查共享设置和 Mac 用户权限。"))
        case "failure":
            stop(tr("屏幕共享认证或连接失败，已断开。"))
        case "closed":
            stop(tr("屏幕共享连接已关闭。"))
        default:
            guard canTransfer, text.hasPrefix("data:"), text.utf8.count <= 87_389,
                  let bytes = Data(base64Encoded: String(text.dropFirst(5))),
                  !bytes.isEmpty, bytes.count <= 65_536 else {
                stop(tr("登录组件通信异常。"))
                return
            }
            transport.write(bytes)
        }
    }

    /// The bridge processes an ordered byte stream, never drop a rectangle.
    /// Keep authentication strictly serialized, then overlap up to 256 KiB.
    private func pump() {
        guard canTransfer, startedReading, !readPending,
              inFlight < (state == .negotiating ? 1:4) else { return }
        readPending=true
        transport.read { [weak self] bytes in
            guard let self, self.canTransfer else {return}
            self.readPending=false
            guard !bytes.isEmpty, bytes.count<=65_536 else {
                self.stop(tr("屏幕共享连接异常。")); return
            }
            self.inFlight+=1
            self.send("data:" + bytes.base64EncodedString())
            self.pump()
        }
    }

    private var canTransfer: Bool {
        state == .negotiating || state == .desktop || state == .checking || state == .holding
    }

    private func connect() {
        deadline(12, tr("连接超时，请检查 Tailscale 和 Mac 屏幕共享。"))
        transport.connect(grant, statusChanged: { [weak self] update in
            guard let self, self.state != .closed, self.state != .holding else {return}
            self.send(update)
        }, ready: { [weak self] in
            guard let self, self.state == .connecting else { return }
            self.state = .negotiating
            self.deadline(120, tr("本次登录超时，已断开。"))
            self.send("open")
        }, failed: { [weak self] in
            self?.stop(tr("无法连接已配对 Mac 的 Tailscale 地址，或连接已中断。"))
        })
    }

    private func send(_ text: String) {
        // Do not interpolate packet contents into executable script text.
        web?.callAsyncJavaScript("window.SkyVNC.receive(value)", arguments: ["value": text],
                                 in: nil, in: .page) { [weak self] result in
            if case .failure = result { self?.stop(tr("登录组件通信中断。")) }
        }
    }

    private func dismissWarning() {
        warning?.dismiss(animated:false)
        warning=nil
    }
    func requestDisconnect() {
        guard state != .closed else {return}
        guard state == .desktop || state == .checking || state == .holding else {
            stop(tr("已取消登录。"))
            return
        }
        guard let presenter=window?.rootViewController, presenter.presentedViewController == nil else {return}
        let sheet=UIAlertController(title:tr("断开后 Mac 可能重新锁屏"),message:tr("保留共享连接即可继续观看。"),preferredStyle:.alert)
        if state == .desktop {
            sheet.addAction(UIAlertAction(title:tr("切回高清"),style:.default){ [weak self] _ in
                guard self?.state == .desktop else {return}
                self?.send("check")
            })
        }
        sheet.addAction(UIAlertAction(title:tr("保持连接"),style:.cancel))
        sheet.addAction(UIAlertAction(title:tr("断开会话"),style:.destructive){[weak self] _ in
            self?.stop(tr("已断开，Mac 可能已重新锁屏。"))
        })
        warning=sheet
        presenter.present(sheet,animated:true)
    }

    func canReturn(after lock: MacLock?,saved:Pairing?) -> Bool {
        state == .checking && grant.stillLocked(lock,saved:saved)
    }

    @objc private func openGuide() {
        guard state == .desktop else {return}
        onGuide?("sharing")
    }

    func returnToDesktop(_ message: String) {
        guard state == .checking else { return }
        state = .desktop
        switchHD.isEnabled=true
        banner.text = message+"  ·  "+tr("查看图文教程")+"  ›"
        banner.textColor = UIColor(red:0.51,green:0.95,blue:0.78,alpha:1)
        banner.isUserInteractionEnabled=true
        banner.accessibilityTraits = .button
        send("show")
    }

    func keepReadOnly() {
        guard state == .checking else { return }
        timeout?.cancel()
        state = .holding
        dismissWarning()
        endEditing(true)
        send("hide")
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        isHidden = true
    }

    func stop(_ reason: String, notify: Bool = true) {
        guard state != .closed else { return }
        state = .closed
        dismissWarning()
        timeout?.cancel()
        timeout = nil
        transport.stop()
        endEditing(true)
        if let page = web {
            page.configuration.userContentController.removeScriptMessageHandler(forName: "skydive")
            page.navigationDelegate = nil
            page.uiDelegate = nil
            page.stopLoading()
            page.evaluateJavaScript("window.SkyVNC?.receive('close')", completionHandler: nil)
            page.removeFromSuperview()
            web = nil
        }
        removeFromSuperview()
        let callback = closeHandler
        closeHandler = nil
        resumeHandler = nil
        if notify { callback?(reason) }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard !allowedInitialLoad, webView === web, state == .loading,
              action.targetFrame?.isMainFrame == true, action.navigationType == .other,
              action.request.url == mainOrigin else {
            decisionHandler(.cancel)
            return
        }
        allowedInitialLoad = true
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        stop(tr("无法加载本地登录组件。"))
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        stop(tr("本地登录组件加载失败。"))
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        stop(tr("登录组件意外退出，已断开。"))
    }
}
