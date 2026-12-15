import UIKit
import AVFoundation
import VisionKit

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

final class RelayController: UIViewController, DataScannerViewControllerDelegate {
    private let home = UIScrollView()
    private let landing = UIStackView()
    private let info = label("在 Mac 运行 DiveRelay，再扫码或粘贴一次性链接。", 16, .lightGray)
    private let scan = button("扫描配对码", "qrcode.viewfinder", filled: true)
    private let surface = VideoSurface()
    private let stage = UIView()
    private let head = UIStackView()
    private let tools = UIStackView()
    private let badge = label("连接中", 13, mint, .semibold)
    private let fps = label("", 12, .white, .medium)
    private let disconnectButton = button("断开", "xmark")
    private let rotate = button("", "rotate.right")
    private let fit = button("全景", "arrow.up.left.and.down.right")
    private let magnify = button("2×", "plus.magnifyingglass")
    private let talk = button("按住说话", "mic.fill", filled: true)
    private let tip = label("", 13, .lightGray)
    private let meter = UIProgressView(progressViewStyle: .bar)
    private let privacy = UIView()
    private let audio = Microphone()
    private var relay: Relay?
    private var mode = AudioMode.off
    private var micGranted = AVAudioApplication.shared.recordPermission == .granted
    private var held = false
    private var press: UInt32 = 0
    private var turning = false
    private var wide = false
    private var hideWork: DispatchWorkItem?
    private var cropWork: DispatchWorkItem?
    private var crop = Crop.full
    private var startCrop = Crop.full
    private var lastSent: Double = 0
    private var size = CGSize(width: 16, height: 10)
    private var framesReceived = false

    override var prefersStatusBarHidden: Bool { relay != nil }
    override var prefersHomeIndicatorAutoHidden: Bool { relay != nil && head.isHidden }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.addSubview(home)
        view.addSubview(stage)
        view.addSubview(privacy)
        privacy.backgroundColor = .black
        privacy.isHidden = true
        stage.isHidden = true
        buildHome()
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
        home.backgroundColor = UIColor(red: 0.035, green: 0.05, blue: 0.055, alpha: 1)
        home.contentInsetAdjustmentBehavior = .never
        let brand = UIStackView(arrangedSubviews: [
            UIImageView(image: UIImage(systemName: "chevron.down.2", withConfiguration:
                UIImage.SymbolConfiguration(pointSize: 22, weight: .heavy))),
            label("DiveRelay", 22, .white, .bold)
        ])
        brand.tintColor = mint
        brand.spacing = 8
        brand.alignment = .center
        let image = UIImageView(image: UIImage(systemName: "macbook.and.iphone", withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 80, weight: .light)))
        image.tintColor = mint
        image.contentMode = .left
        let heading = label("连接你的 Mac", 33, .white, .bold)
        let privacyText = label("屏幕仅供查看 · 麦克风默认关闭\n开口前请先在 Mac 上启动 Skydive。", 13, .secondaryLabel)
        let pasteConfig = UIPasteControl.Configuration()
        pasteConfig.baseBackgroundColor = panel
        pasteConfig.baseForegroundColor = .white
        pasteConfig.cornerStyle = .large
        pasteConfig.displayMode = .iconAndLabel
        let paste = UIPasteControl(configuration: pasteConfig)
        pasteConfiguration = UIPasteConfiguration(forAccepting: NSString.self)
        paste.target = self
        paste.accessibilityLabel = "粘贴配对链接"
        scan.addTarget(self, action: #selector(startScan), for: .touchUpInside)
        scan.isHidden = !DataScannerViewController.isSupported
        landing.axis = .vertical
        landing.alignment = .fill
        landing.spacing = 14
        for v in [brand, image, heading, info, scan, paste, privacyText] as [UIView] { landing.addArrangedSubview(v) }
        landing.setCustomSpacing(54, after: brand)
        landing.setCustomSpacing(28, after: image)
        landing.setCustomSpacing(32, after: info)
        landing.setCustomSpacing(20, after: paste)
        brand.arrangedSubviews.first?.setContentHuggingPriority(.required, for: .horizontal)
        scan.heightAnchor.constraint(equalToConstant: 56).isActive = true
        paste.heightAnchor.constraint(equalToConstant: 56).isActive = true
        home.addSubview(landing)
    }

    private func buildPlayer() {
        surface.display.videoGravity = .resizeAspect
        stage.backgroundColor = .black
        for v in [surface, head, tools, talk, meter, tip] as [UIView] { stage.addSubview(v) }
        head.alignment = .center
        head.spacing = 10
        head.layer.cornerRadius = 16
        head.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        head.isLayoutMarginsRelativeArrangement = true
        head.layoutMargins = UIEdgeInsets(top: 2, left: 14, bottom: 2, right: 2)
        badge.numberOfLines = 1
        fps.numberOfLines = 1
        fps.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        fps.textAlignment = .right
        fps.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        disconnectButton.tintColor = coral
        disconnectButton.configuration?.baseForegroundColor = coral
        [badge, fps, disconnectButton].forEach(head.addArrangedSubview)
        disconnectButton.addAction(UIAction { [weak self] _ in
            self?.disconnect("手机已断开。请在 Mac 确认 Skydive 已停止监听。")
        }, for: .touchUpInside)
        for b in [rotate, magnify, fit] { tools.addArrangedSubview(b) }
        tools.spacing = 7
        tools.distribution = .fillProportionally
        rotate.accessibilityLabel = "切换横竖屏"
        rotate.addAction(UIAction { [weak self] _ in self?.turn() }, for: .touchUpInside)
        magnify.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            update(Crop(x: crop.x, y: crop.y, zoom: crop.zoom < 2 ? 2 : 4))
            showControls()
        }, for: .touchUpInside)
        fit.addAction(UIAction { [weak self] _ in self?.update(.full); self?.showControls() }, for: .touchUpInside)
        talk.addTarget(self, action: #selector(pressDown), for: .touchDown)
        talk.addTarget(self, action: #selector(stopSpeaking), for: [.touchUpInside,.touchUpOutside,.touchCancel,.touchDragExit])
        talk.isExclusiveTouch = true
        meter.progressTintColor = mint
        meter.trackTintColor = panel
        tip.textAlignment = .center
        tip.numberOfLines = 2
        let one = UITapGestureRecognizer(target: self, action: #selector(toggle))
        let twice = UITapGestureRecognizer(target: self, action: #selector(doubleTap))
        twice.numberOfTapsRequired = 2
        one.require(toFail: twice)
        let drag = UIPanGestureRecognizer(target: self, action: #selector(pan))
        drag.maximumNumberOfTouches = 1
        for g in [one, twice, drag, UIPinchGestureRecognizer(target: self, action: #selector(pinch))] {
            surface.addGestureRecognizer(g)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        privacy.frame = view.bounds
        home.frame = view.bounds
        let width = min(408, view.bounds.width - 56)
        let height = landing.systemLayoutSizeFitting(CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        let insets = view.safeAreaInsets
        let y = max(insets.top + 26, (view.bounds.height - height)/2)
        landing.frame = CGRect(x: (view.bounds.width - width)/2, y: y, width: width, height: height)
        home.contentSize = CGSize(width: view.bounds.width, height: y + height + insets.bottom + 20)

        let canvas = view.bounds.size
        let w = turning ? canvas.height : canvas.width
        let h = turning ? canvas.width : canvas.height
        wide = w > h
        stage.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        stage.center = CGPoint(x: canvas.width/2, y: canvas.height/2)
        stage.transform = turning ? CGAffineTransform(rotationAngle: .pi/2) : .identity
        surface.frame = stage.bounds
        let edge = max(16, turning ? max(insets.top,insets.bottom) : max(insets.left,insets.right))
        let top = max(12, turning ? insets.left : insets.top)
        let bottom = h - max(16, turning ? insets.right : insets.bottom)
        head.frame = CGRect(x: edge, y: top, width: w-2*edge, height: 46)
        if wide {
            tools.frame = CGRect(x: edge, y: bottom-46, width: min(255, w*0.43), height: 46)
            talk.frame = CGRect(x: w-edge-175, y: bottom-50, width: 175, height: 50)
        } else {
            tools.frame = CGRect(x: edge, y: bottom-156, width: w-2*edge, height: 46)
            talk.frame = CGRect(x: edge, y: bottom-94, width: w-2*edge, height: 58)
        }
        tip.frame = CGRect(x: edge, y: bottom-30, width: w-2*edge, height: 32)
        meter.frame = CGRect(x: talk.frame.minX + 14, y: talk.frame.minY - 6, width: talk.frame.width - 28, height: 3)
        tip.isHidden = wide || head.isHidden
        meter.isHidden = !held
    }
    override func paste(itemProviders: [NSItemProvider]) {
        guard relay == nil, let provider = itemProviders.first else { return }
        _ = provider.loadObject(ofClass: NSString.self) { [weak self] value, _ in
            DispatchQueue.main.async { self?.pair(value as? String ?? "") }
        }
    }

    @objc private func startScan() {
        guard DataScannerViewController.isAvailable else {
            info.text = "当前无法扫码，请授权相机或粘贴链接。"
            return
        }
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced, recognizesMultipleItems: false, isHighlightingEnabled: true)
        scanner.delegate = self
        present(scanner, animated: true) { [weak self] in
            do { try scanner.startScanning() }
            catch {
                scanner.dismiss(animated: true)
                self?.info.text = "请允许相机访问，或粘贴配对链接。"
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
            info.text = "请使用 Mac 生成的完整 HTTPS 配对链接。"
            return
        }
        confirm(pairing)
    }

    private func confirm(_ pairing: Pairing) {
        guard relay == nil else { return }
        let alert = UIAlertController(title: "连接这台 Mac？", message: pairing.name, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "连接", style: .default) { [weak self] _ in self?.connect(pairing) })
        present(alert, animated: true)
    }

    func connect(_ pairing: Pairing) {
        guard relay == nil else { return }
        let connection = Relay(surface.display.sampleBufferRenderer)
        connection.feedback = { [weak self, weak connection] f in
            guard let self, let connection, self.relay === connection else { return }
            self.render(f)
        }
        connection.interrupted = { [weak self, weak connection] in
            guard let self, self.relay === connection else { return }
            self.stopSpeaking()
            self.tip.text = "语音连接不稳定，请重新按住发送。"
        }
        connection.ended = { [weak self, weak connection] reason in
            guard let self, self.relay === connection else { return }
            self.disconnect(reason)
        }
        relay = connection
        badge.text = "连接中"
        fps.text = ""
        tip.text = "等待 Mac 画面"
        home.isHidden = true
        stage.isHidden = false
        view.setNeedsLayout()
        talk.isEnabled = false
        talk.isHidden = true
        showControls()
        UIApplication.shared.isIdleTimerDisabled = true
        setNeedsStatusBarAppearanceUpdate()
        connection.open(pairing)
    }

    private func render(_ f: Feedback) {
        let first = !framesReceived && f.frames > 0
        framesReceived = f.frames > 0
        if framesReceived {
            size = CGSize(width: f.size.0, height: f.size.1)
            fps.text = "\(f.size.0)×\(f.size.1)  \(f.fps) fps"
        }
        if mode != f.mode || first {
            mode = f.mode
            updateTalk()
            if first { showControls() }
        }
        badge.text = held ? (mode == .meter ? "测音中" : "发送中") :
            (mode == .off ? "仅观看" : mode == .meter ? "仅测音" : "BlackHole")
        badge.textColor = held ? coral : mint
        meter.progress = Float(f.volume)
    }

    private func updateTalk() {
        let visible = mode != .off && framesReceived
        talk.isHidden = !visible || head.isHidden
        talk.isEnabled = visible
        talk.configuration?.title = !micGranted ? "启用麦克风" :
            (held ? (mode == .meter ? "测音中" : "正在说话") : (mode == .meter ? "按住测音" : "按住说话"))
        talk.configuration?.baseBackgroundColor = held ? coral : mint
        tip.text = mode == .meter ? "只显示音量，不会送入 Skydive" :
            (mode == .off ? "双击放大，拖动查看局部" : "松手停止送音，Skydive 仍可能监听")
        meter.isHidden = !held
    }

    @objc private func pressDown() {
        guard let relay, mode != .off, framesReceived, !held else { return }
        guard micGranted else {
            AVAudioApplication.requestRecordPermission { [weak self] allowed in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.micGranted = allowed
                    self.updateTalk()
                    if !allowed { self.tip.text = "请在系统设置中允许麦克风访问" }
                }
            }
            return
        }
        held = true
        press &+= 1
        hideWork?.cancel()
        updateTalk()
        relay.begin(press)
        do { try audio.start(id: press, relay: relay) }
        catch {
            stopSpeaking()
            tip.text = "无法打开麦克风，请检查权限或音频设备。"
        }
    }

    @objc private func stopSpeaking() {
        guard held else { return }
        held = false
        relay?.release()
        audio.stop()
        updateTalk()
        showControls()
    }

    func suspend() {
        guard isViewLoaded else { return }
        stopSpeaking()
        privacy.isHidden = false
    }

    func resume() {
        privacy.isHidden = true
        micGranted = AVAudioApplication.shared.recordPermission == .granted
        if relay != nil { updateTalk() }
    }

    func disconnect(_ reason: String) {
        guard let connection = relay else { return }
        stopSpeaking()
        relay = nil
        connection.close()
        cropWork?.cancel()
        hideWork?.cancel()
        surface.display.sampleBufferRenderer.flush(removingDisplayedImage: true)
        stage.isHidden = true
        home.isHidden = false
        turning = false
        crop = .full
        magnify.configuration?.title = "2×"
        mode = .off
        framesReceived = false
        info.text = reason
        view.setNeedsLayout()
        UIApplication.shared.isIdleTimerDisabled = false
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        turning = false
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.showControls() }
    }

    private func turn() {
        turning.toggle()
        view.setNeedsLayout()
        UIView.animate(withDuration: 0.22) { self.view.layoutIfNeeded() }
        showControls()
    }

    private func hideControls() {
        guard !held, framesReceived else { return }
        for v in [head, tools, talk, tip] as [UIView] { v.isHidden = true }
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    private func showControls() {
        guard relay != nil else { return }
        head.isHidden = false
        tools.isHidden = false
        tip.isHidden = wide
        talk.isHidden = mode == .off || !framesReceived
        hideWork?.cancel()
        if wide && !held {
            let item = DispatchWorkItem { [weak self] in self?.hideControls() }
            hideWork = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: item)
        }
        setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    @objc private func toggle() {
        if head.isHidden { showControls() } else { hideControls() }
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
        guard picture.contains(p) else { return }
        update(crop.zoom > 1 ? .full : focus(p, start: crop, zoom: 2))
    }

    @objc private func pinch(_ gesture: UIPinchGestureRecognizer) {
        if gesture.state == .began { startCrop = crop }
        update(focus(gesture.location(in: surface), start: startCrop, zoom: startCrop.zoom * gesture.scale))
    }

    @objc private func pan(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began { startCrop = crop }
        guard startCrop.zoom > 1 else { return }
        let d = gesture.translation(in: surface)
        update(Crop(x: startCrop.x - d.x / picture.width / startCrop.zoom,
                    y: startCrop.y - d.y / picture.height / startCrop.zoom, zoom: startCrop.zoom))
    }

    private func update(_ next: Crop) {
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
