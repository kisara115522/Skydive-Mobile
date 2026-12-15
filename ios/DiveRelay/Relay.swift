import AVFoundation
import Foundation

enum AudioMode: String {
    case off, meter, blackhole, mobile

    static func from(_ fields: [String: Any]) -> Self {
        let mode = Self(rawValue: fields["mode"] as? String ?? "") ?? .off
        if mode == .blackhole, fields["mic"] as? String == "mobile" { return .mobile }
        return mode
    }
}

enum SkydiveAction: String, CaseIterable {
    case open, listen, end

    var title: String {
        switch self {
        case .open: return tr("打开 Skydive")
        case .listen: return tr("开始监听")
        case .end: return tr("结束监听")
        }
    }
}

// One outstanding command per session. A result is never inferred from
// microphone activity, socket delivery or the appearance of a video frame.
struct SkydiveCommands {
    private(set) var enabled = false
    private(set) var pending: SkydiveAction?
    private var sentAt = 0.0
    private var beacon: UInt32 = 0
    private var lastTick = 0.0

    mutating func observe(_ value: Any?, beacon: UInt32, now: Double) {
        guard beacon > self.beacon else { return }
        self.beacon = beacon
        lastTick = now
        enabled = isTrue(value)
    }

    private func isTrue(_ value: Any?) -> Bool {
        guard let number = value as? NSNumber,
              CFGetTypeID(number) == CFBooleanGetTypeID() else { return false }
        return number.boolValue
    }

    mutating func issue(_ action: SkydiveAction, at now: Double) -> [String: Any]? {
        guard enabled, pending == nil, now - lastTick < 0.30 else { return nil }
        pending = action
        sentAt = now
        return ["type":"skydive", "action":action.rawValue, "beacon":beacon]
    }

    mutating func receipt(_ fields: [String: Any]) -> (Bool, String)? {
        guard let pending, fields["type"] as? String == "skydive",
              fields["action"] as? String == pending.rawValue,
              let status = fields["ok"] as? NSNumber, CFGetTypeID(status) == CFBooleanGetTypeID(),
              let raw = fields["message"] as? String else { return nil }
        let message = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return nil }
        self.pending = nil
        return (status.boolValue, String(message.prefix(120)))
    }

    mutating func check(_ now: Double) -> Bool {
        if now - lastTick >= 0.30 { enabled = false }
        guard pending != nil, now - sentAt >= 8 else { return false }
        pending = nil
        return true
    }
}

enum PointerAction: String {
    case move, click, down, drag, up, cancel
}

struct Feedback {
    let mode: AudioMode
    let volume: Double
    let frames: Int
    let size: (Int, Int)
    let fps: Int
    let clicks: Bool
    let pointer: Bool
}

final class Relay: NSObject, URLSessionWebSocketDelegate, @unchecked Sendable {
    var feedback: ((Feedback) -> Void)?
    var ended: ((String) -> Void)?
    var ready: ((Pairing, Bool) -> Void)?
    private(set) var retryable = false
    private(set) var macLock: MacLock?
    var interrupted: (() -> Void)?
    var skydiveAvailable: ((Bool) -> Void)?
    var skydiveResult: ((Bool, String) -> Void)?
    private var commands = SkydiveCommands()
    private var pointerAllowed = false
    private let worker = DispatchQueue(label: "DiveRelay.socket", qos: .userInteractive)
    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private let video: VideoDecoder
    private enum Phase { case opening, challenge, verifying, watching }
    private var phase = Phase.opening
    private var identity: Pairing?
    private var enrolling = false
    private var lanPin: LANPin?
    private var pinVerified = false
    private var watchdog: DispatchSourceTimer?
    private var lastTick: Double = 0
    private var lastIDR: Double = 0
    private var lastReport: Double = 0
    private var reportFrames = 0
    private var fps = 0
    private var beacon: UInt32 = 0
    private var active: UInt32 = 0
    private var accepted = false
    private var seq: UInt32 = 0
    private var inflight = 0
    private var silentSince: Double = 0
    private var mode = AudioMode.off

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    init(_ renderer: AVSampleBufferVideoRenderer) {
        video = VideoDecoder(renderer: renderer)
    }

    func open(_ pairing: Pairing) {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 12
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.underlyingQueue = worker
        let session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
        self.session = session
        identity = pairing
        enrolling = pairing.secret != nil
        lanPin = pairing.pin
        pinVerified = false
        let task = session.webSocketTask(with: pairing.request)
        task.maximumMessageSize = 12_000_016
        socket = task
        lastTick = now
        lastReport = now
        let timer = DispatchSource.makeTimerSource(queue: worker)
        timer.schedule(deadline: .now() + .milliseconds(100), repeating: .milliseconds(100))
        timer.setEventHandler { [weak self] in self?.checkHealth() }
        watchdog = timer
        timer.resume()
        task.resume()
    }

    private func checkHealth() {
        let age = now - lastTick
        let enabled = commands.enabled
        if commands.check(now) {
            report(false, tr("Mac 尚未确认操作，请查看画面核实。"))
        }
        if enabled && !commands.enabled { availability(false) }
        if age > (beacon == 0 ? 12 : 5) {
            finish(tr("连接超时，请检查网络。"), retry: true)
        } else if active != 0, age > 0.32 || (!accepted && now - silentSince > 0.45) {
            cancelTalk()
        }
    }

    func close() {
        worker.async { self.finish(nil) }
    }

    private func finish(_ message: String?, retry: Bool = false, code: Int? = nil) {
        guard let task = socket else { return }
        let status = code ?? task.closeCode.rawValue
        var reason = message
        retryable = retry
        if status == 4001 || macLock != nil {
            let state = macLock ?? MacLock()
            macLock = state
            retryable = false
            reason = state.description
            active = 0
            commands = SkydiveCommands()
        } else if status == 1008 {
            retryable = false
            reason = enrolling ? tr("配对码无效或已过期，请重新扫码。") : tr("Mac 已拒绝此设备，请重新配对。")
        } else if status == 4002 {
            retryable = true
            reason = tr("网络超时，请在 Mac 选择「1280 · 省流」。")
        } else if status == 1013 {
            retryable = true
            reason = tr("Mac 暂时忙碌，请稍后重试。")
        }
        if active != 0 { stopTalk() }
        if message == nil, phase == .watching {
            task.send(.string(#"{"type":"close"}"#)) { _ in }
        }
        socket = nil
        identity = nil
        task.cancel(with: .normalClosure, reason: nil)
        watchdog?.cancel()
        watchdog = nil
        session?.invalidateAndCancel()
        session = nil
        if let reason { DispatchQueue.main.async { self.ended?(reason) } }
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard let pin = lanPin else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        guard session === self.session, !space.isProxy(),
              space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = space.serverTrust, pin.verify(trust, host: space.host, port: space.port) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            finish(tr("Mac 证书与配对信息不符或已失效，请重新扫码。"))
            return
        }
        pinVerified = true
        completionHandler(.useCredential, URLCredential(trust: trust))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
        finish(tr("配对地址发生跳转，请核对链接。"))
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {
        guard let identity, webSocketTask === socket, phase == .opening else { return }
        guard lanPin == nil || pinVerified else {
            finish(tr("未能确认 Mac 的局域网证书，请重新扫码。"))
            return
        }
        self.identity = identity.withoutToken()
        phase = .challenge
        control(identity.greeting)
        next()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        finish(tr("连接已结束，请检查 Mac 主机状态。"), retry: true)
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        finish(tr("主机已断开。"), retry: true, code: closeCode.rawValue)
    }

    private func next() {
        socket?.receive { [weak self] result in
            guard let self else { return }
            worker.async {
                guard self.socket != nil else { return }
                guard case .success(let message) = result else {
                    self.finish(tr("未能接收画面，请检查主机。"), retry: true)
                    return
                }
                self.next()
                switch message {
                case .data(let data):
                    guard self.phase == .watching, data.count > 13 else {
                        self.finish(tr("无效的视频数据。"))
                        return
                    }
                    self.send(.string("ack:\(data.word(0))"))
                    if !self.video.consume(data), self.now - self.lastIDR > 0.25 {
                        self.lastIDR = self.now
                        self.control(["type":"key"])
                    }
                case .string(let text):
                    self.handle(text)
                @unknown default: self.finish(tr("不支持的主机协议。"))
                }
            }
        }
    }

    private func send(_ message: URLSessionWebSocketTask.Message, audio: Bool = false) {
        socket?.send(message) { [weak self] error in
            guard let self, audio || error != nil else { return }
            worker.async {
                if audio { self.inflight -= 1 }
                if error != nil { self.finish(tr("网络已中断。"), retry: true) }
            }
        }
    }

    private func control(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return }
        send(.string(String(decoding: data, as: UTF8.self)))
    }

    private func handle(_ text: String) {
        guard text.utf8.count <= 4096,
              let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let type = object["type"] as? String else { return }
        switch phase {
        case .opening:
            return
        case .challenge:
            guard type == "challenge", let nonce = object["nonce"] as? String,
                  let proof = try? identity?.signature(nonce: nonce) else {
                finish(tr("无效的配对请求。"))
                return
            }
            phase = .verifying
            control(["type":"proof", "signature":proof])
            return
        case .verifying:
            guard type == "ready", let identity else {
                finish(tr("设备验证未通过，请检查配对状态。"))
                return
            }
            phase = .watching
            self.identity = nil
            let fresh = enrolling
            enrolling = false
            DispatchQueue.main.async { self.ready?(identity, fresh) }
            return
        case .watching:
            break
        }
        if type == "locked" {
            macLock = MacLock(object)
            finish(macLock?.description, code: 4001)
            return
        }
        if type == "gate", active != 0 {
            if (object["press"] as? UInt32) == active { accepted = true }
            if (object["denied"] as? UInt32) == active { cancelTalk() }
        }
        if type == "skydive" {
            if let (ok, message) = commands.receipt(object) { report(ok, tr(message)) }
            return
        }
        guard type == "tick", let id = object["beacon"] as? UInt32, id > beacon else { return }
        beacon = id
        lastTick = now
        mode = AudioMode.from(object)
        let previous = commands.enabled
        commands.observe(video.frames > 0 ? object["skydive"] : nil, beacon: id, now: lastTick)
        if previous != commands.enabled { availability(commands.enabled) }
        if active != 0, mode == .off || (accepted && object["press"] as? UInt32 != active) {
            cancelTalk()
        }
        control(["type":"pong", "beacon":id, "press":active])
        if lastTick - lastReport >= 1 {
            fps = Int((Double(video.frames - reportFrames) / (lastTick - lastReport)).rounded())
            lastReport = lastTick
            reportFrames = video.frames
        }
        let peak = min(1, max(0, (object["peak"] as? Double ?? 0) / 25500))
        let clicks = (object["clicks"] as? Bool) == true
        pointerAllowed = clicks && (object["pointer"] as? Bool) == true
        let stats = Feedback(mode: mode, volume: peak, frames: video.frames, size: video.resolution, fps: fps,
                             clicks: clicks, pointer: pointerAllowed)
        DispatchQueue.main.async { self.feedback?(stats) }
    }

    private func availability(_ value: Bool) {
        DispatchQueue.main.async { self.skydiveAvailable?(value) }
    }

    private func report(_ ok: Bool, _ text: String) {
        DispatchQueue.main.async { self.skydiveResult?(ok, text) }
    }

    func request(_ action: SkydiveAction) {
        let tapped = now
        worker.async {
            guard self.socket?.state == .running, self.phase == .watching,
                  self.active == 0, self.now - tapped < 0.30,
                  let message = self.commands.issue(action, at: self.now) else {
                self.report(false, tr("操作未发送，请确认连接并松开说话按钮。"))
                return
            }
            self.control(message)
        }
    }

    func pointer(_ action: PointerAction, at position: CGPoint) {
        let captured = now
        worker.async {
            guard self.socket?.state == .running, self.phase == .watching,
                  (0...1).contains(position.x), (0...1).contains(position.y) else { return }
            let fresh = self.now - self.lastTick < 0.30 && self.now - captured < 0.30
            let enabled = self.pointerAllowed && self.active == 0 && self.video.frames > 0 && fresh
            // A delayed drag end may release the button but must never move the pointer.
            guard enabled || action == .cancel || action == .up else { return }
            self.control(["type":"pointer", "action":(enabled ? action : .cancel).rawValue,
                          "x":position.x, "y":position.y, "beacon":self.beacon])
        }
    }

    func view(_ crop: Crop) {
        worker.async {
            guard self.phase == .watching else { return }
            self.control(["type":"view","x":crop.x,"y":crop.y,"zoom":crop.zoom])
        }
    }

    func begin(_ id: UInt32) {
        worker.async {
            guard self.socket != nil, self.phase == .watching, self.mode != .off, self.active == 0,
                  self.now - self.lastTick < 0.3 else {
                DispatchQueue.main.async { self.interrupted?() }
                return
            }
            self.active = id
            self.seq = 0
            self.accepted = false
            self.silentSince = self.now
            self.control(["type":"down","press":id,"beacon":self.beacon])
        }
    }

    func transmit(_ pcm: Data, for id: UInt32, captured: TimeInterval) {
        worker.async {
            guard self.active == id, id > 0, self.socket != nil, self.inflight < 3,
                  self.now - self.lastTick < 0.3, self.now - captured < 0.07, pcm.count == 960 else { return }
            var data = Data(capacity: 972)
            data.appendWord(id)
            data.appendWord(self.seq)
            data.appendWord(self.beacon)
            data.append(pcm)
            self.seq &+= 1
            self.inflight += 1
            self.send(.data(data), audio: true)
        }
    }

    func release() {
        worker.async { self.stopTalk() }
    }

    private func stopTalk() {
        guard active != 0 else { return }
        let id = active
        active = 0
        accepted = false
        control(["type":"up","press":id])
    }

    private func cancelTalk() {
        stopTalk()
        DispatchQueue.main.async { self.interrupted?() }
    }
}
