import XCTest
import AVFoundation
import Security
import CryptoKit
import CoreImage
import ImageIO
@testable import DiveRelay

final class RelayTests: XCTestCase {
    private let token = String(repeating: "x", count: 32)

    @MainActor
    func testBothLanguagesAndNativeGuide() throws {
        let original=AppLanguage.selection
        defer { AppLanguage.choose(original) }
        for code in ["en","zh"] {
            AppLanguage.choose(code)
            let english=code=="en"
            XCTAssertEqual(AppLanguage.english,english)
            XCTAssertEqual(SkydiveAction.listen.title,english ? "Start Listening":"开始监听")
            XCTAssertEqual(SkydiveAction.end.title,english ? "End Listening":"结束监听")
            XCTAssertEqual(tr("按住说话"),english ? "Hold to Talk":"按住说话")
            let steps=try GuideStep.load()
            XCTAssertEqual(steps.first?.title,english ? "Allow Screen Recording on Mac":"授权 Mac 共享屏幕")
            for step in steps {XCTAssertNotNil(step.picture,step.image)}
        }
    }

    @MainActor
    func testVoiceViewportAndGuideRoutes() throws {
        let original=AppLanguage.selection
        defer {AppLanguage.choose(original)}
        for locale in ["en","zh"] {
            AppLanguage.choose(locale)
            let steps=try GuideStep.load()
            for (key,target) in [("未收到画面，请检查 Mac 录屏权限和网络。","screen"),
                                 ("麦克风设备不可用，请切换到测音模式。","sound"),
                                 ("身份验证失败","pair"), ("连接已断开","offline")] {
                let topic=GuideRoute.topic(tr(key))
                XCTAssertEqual(topic,target)
                XCTAssertTrue(steps.contains { step in step.help.contains {$0.open==topic} })
            }
        }
        for bounds in [CGRect(x:0,y:0,width:844,height:390),
                       CGRect(x:0,y:0,width:390,height:844),CGRect(x:0,y:0,width:1024,height:768)] {
            for size in [CGSize(width:1920,height:1080), CGSize(width:720,height:1280),
                         CGSize(width:3024,height:1964),CGSize(width:3440,height:1440)] {
                let limit=bounds.height-(bounds.width>bounds.height ? 77:141)
                let frame=RelayController.desktopFrame(canvas:bounds,video:size,limit:limit)
                let content=AVMakeRect(aspectRatio:size,insideRect:frame)
                XCTAssertLessThanOrEqual(content.maxY,limit+0.01)
                XCTAssertEqual(content.midX,bounds.midX,accuracy:0.01)
                XCTAssertGreaterThanOrEqual(content.minY,-0.01)
            }
        }
    }

    func testOfflineGuideIsPackaged() throws {
        let steps=try GuideStep.load()
        XCTAssertEqual(steps.count,9)
        for step in steps {
            XCTAssertNotNil(step.picture,step.image)
            for key in step.examples ?? [] { XCTAssertNotNil(step.screenshot(key),key) }
            XCTAssertFalse(step.title.isEmpty || step.body.isEmpty)
            XCTAssertTrue(Set(step.actions).isSubset(of:["tailscale","dns","source","releases","settings","photo","scan"]))
        }
    }

    /// Generate a screenshot in memory. No PhotoKit access or simulator photos.
    @MainActor
    private func screenshot(_ codes: [String]) throws -> CGImageSource {
        let ctx = CIContext(options: [.useSoftwareRenderer: true])
        let images: [CGImage] = try codes.map { code in
            let filter = try XCTUnwrap(CIFilter(name: "CIQRCodeGenerator"))
            filter.setValue(Data(code.utf8), forKey: "inputMessage")
            filter.setValue("M", forKey: "inputCorrectionLevel")
            let image = try XCTUnwrap(filter.outputImage)
            return try XCTUnwrap(ctx.createCGImage(image, from: image.extent))
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: max(1, codes.count) * 640, height: 720)
        let data = UIGraphicsImageRenderer(size: size, format: format).pngData { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            renderer.cgContext.interpolationQuality = .none
            for (index, code) in images.enumerated() {
                let width = code.width * (504 / code.width)
                let destination = CGRect(x: index * 640 + (640-width)/2, y: (720-width)/2, width: width, height: width)
                UIImage(cgImage: code).draw(in: destination)
            }
        }
        return try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
    }

    @MainActor
    func testScreenshotPairingCode() throws {
        let ordinary = "https://mac.example:8443/#" + token
        let pin = String(repeating: "ab", count: 32)
        let local = "https://192.168.1.2:8443/#" + token + "." + pin
        let pair = try PairingImage.read(screenshot([ordinary])).get()
        XCTAssertEqual(pair.name, "mac.example")
        XCTAssertEqual(pair.secret, token)
        XCTAssertNil(pair.pin)
        let pinned = try PairingImage.read(screenshot([local])).get()
        XCTAssertEqual(pinned.name, "192.168.1.2")
        XCTAssertEqual(pinned.pin?.sha256, pin)
        XCTAssertEqual(pinned.secret, token)
    }

    @MainActor
    func testRejectAmbiguousScreenshots() throws {
        let first = "https://mac.example:8443/#" + token
        let second = "https://another.example:8443/#" + token
        let unknown = "https://example.org/ordinary"
        func expect(_ error: PairingImage.Failure, _ codes: [String]) throws {
            let source = try screenshot(codes)
            guard case .failure(let failure) = PairingImage.read(source) else {
                return XCTFail("Invalid or ambiguous photo must not pair")
            }
            XCTAssertEqual(failure, error)
        }
        try expect(.missing, [])
        try expect(.multiple, [first, second])
        try expect(.multiple, [first, unknown])
        try expect(.invalid, [unknown])
        try expect(.invalid, ["https://10.1.2.3:8443/#" + token + ".invalid"])
        try expect(.invalid, ["http://127.0.0.1:18861/#" + token])
        XCTAssertThrowsError(try PairingImage.parse([first + "\n" + second]).get())
        XCTAssertThrowsError(try PairingImage.parse(["https://mac.example@unknown.example:8443/#" + token]).get())
        XCTAssertThrowsError(try PairingImage.parse([first, nil]).get())
    }

    func testRemoteAddressUsesOnlySavedTailnetHost() throws {
        let pair = try XCTUnwrap(Pairing("https://my-mac.dev123.ts.net:8443/#" + token))
        let lock = MacLock(["sharing":true,"tailnet":true,"url":"screens://untrusted.invalid",
                            "host":"untrusted.invalid","port":1234])
        XCTAssertNil(SavedScreen(pair, lock: lock))
        let remembered = pair.withoutToken()
        let address = try XCTUnwrap(SavedScreen(remembered, lock: lock))
        XCTAssertEqual(address.url.absoluteString, "screens://my-mac.dev123.ts.net")
        XCTAssertNil(address.url.user)
        XCTAssertNil(address.url.password)
        XCTAssertNil(address.url.query)
        XCTAssertNil(address.url.fragment)
        XCTAssertNil(SavedScreen(remembered, lock: MacLock(["tailnet":false])))
        XCTAssertNil(MacLock(["sharing":1]).sharing)
        XCTAssertNil(MacLock(["sharing":"true"]).sharing)
        for host in ["192.168.1.1", "mac.local", "ts.net", "badts.net", "host.ts.net",
                     "mac.net.ts.net.attacker.org", "mac..ts.net", "-mac.test.ts.net", "mac.test.ts.net.",
                     "foo@mac.dev.ts.net", "mac.dev.ts.net?password=bad", "bad_host.dev.ts.net",
                     "mac.dev.ts.net/%2e", "mac.dev.ts.net:9000", "m%61c.dev.ts.net"] {
            if let device = Pairing("https://\(host):8443/#" + token) {
                XCTAssertNil(SavedScreen(device.withoutToken(), lock: lock), host)
            }
        }
    }

    func testLoginReturnIsExplicitAndOneShot() throws {
        let a = try XCTUnwrap(Pairing("https://a.home.ts.net:8443/#" + token))
        let b = try XCTUnwrap(Pairing("https://b.home.ts.net:8443/#" + token))
        let first = try XCTUnwrap(SavedScreen(a.withoutToken(), lock: nil))
        let second = try XCTUnwrap(SavedScreen(b.withoutToken(), lock: nil))
        var event = LoginReturn()
        XCTAssertFalse(event.consume(first))
        event.begin(first)
        event.didOpen(false)
        event.didLeave()
        XCTAssertFalse(event.consume(first))
        event.begin(first)
        event.didOpen(true)
        XCTAssertFalse(event.consume(first))
        event.didLeave()
        XCTAssertFalse(event.consume(second))
        XCTAssertFalse(event.consume(first))
        event.begin(first)
        event.didLeave()
        event.didOpen(true)
        XCTAssertTrue(event.consume(first))
        XCTAssertFalse(event.consume(first))
    }

    func testOriginAndCredentialSeparation() throws {
        let pair = try XCTUnwrap(Pairing("https://mac.example:8443/#" + token))
        XCTAssertEqual(pair.request.url?.absoluteString, "wss://mac.example:8443/stream")
        XCTAssertEqual(pair.request.value(forHTTPHeaderField: "Origin"), "https://mac.example:8443")
        XCTAssertEqual(pair.secret, token)
        XCTAssertNil(Pairing("http://mac.example:8443/#" + token))
        XCTAssertNil(Pairing("https://mac.example:8443/?secret=123#" + token))
        XCTAssertNil(Pairing("https://other@mac.example:8443/#" + token))
        XCTAssertNil(Pairing("https://mac.example:8443/#x"))
    }

    func testLANPairingSyntax() throws {
        let digest = String(repeating: "06ad", count: 16)
        let fragment = token + "." + digest
        XCTAssertNil(Pairing("https://100.64.0.2:8443/#\(token)"))
        for host in ["100.64.0.1", "100.127.255.254", "10.1.2.3", "192.168.11.8", "172.16.0.1", "172.31.255.2"] {
            let pair = try XCTUnwrap(Pairing("https://\(host):8443/#\(fragment)"))
            XCTAssertEqual(pair.pin?.sha256, digest)
            XCTAssertEqual(pair.secret, token)
            XCTAssertEqual(pair.request.url?.absoluteString, "wss://\(host):8443/stream")
            XCTAssertEqual(pair.request.value(forHTTPHeaderField: "Origin"), "https://\(host):8443")
        }
        for invalid in ["100.63.255.255","100.128.0.0","100.065.0.1","127.0.0.1", "192.0.2.1", "172.15.1.1", "172.32.1.1", "169.254.1.2",
                        "10.01.2.3", "10.1.0.256", "10.1.1", "[::1]", "mac.example", "10.1.2.3."] {
            XCTAssertNil(Pairing("https://\(invalid):8443/#\(fragment)"), invalid)
        }
        for suffix in ["", digest + ".", "0", digest.uppercased(), String(repeating: "g", count: 64)] {
            XCTAssertNil(Pairing("https://10.1.2.3:8443/#\(token).\(suffix)"))
        }
        XCTAssertNil(Pairing("http://10.1.2.3:8443/#\(fragment)"))
        XCTAssertNil(try XCTUnwrap(Pairing("https://mac.example:8443/#\(token)")).pin)
    }

    func testSignatureAndTokenRedaction() throws {
        let device = try XCTUnwrap(Pairing("https://mac.example:8443/#" + token))
        XCTAssertEqual(device.greeting["type"], "enroll")
        XCTAssertEqual(device.greeting["token"], token)
        XCTAssertThrowsError(try device.serialized())
        let persisted = try device.withoutToken().serialized()
        XCTAssertFalse(String(decoding: persisted, as: UTF8.self).contains(token))
        let loaded = try Pairing(record: persisted)
        XCTAssertEqual(loaded.greeting["type"], "resume")
        XCTAssertNil(loaded.greeting["token"])
        let publicKey = try XCTUnwrap(loaded.greeting["publicKey"])
        let keyBytes = try XCTUnwrap(Data(base64Encoded: publicKey))
        XCTAssertEqual(keyBytes.count, 65)
        XCTAssertEqual(keyBytes.first, 4)
        let verifier = try P256.Signing.PublicKey(x963Representation: keyBytes)
        let nonce = String(repeating: "ab", count: 32)
        let sig = try XCTUnwrap(Data(base64Encoded: try loaded.signature(nonce: nonce)))
        let proof = try P256.Signing.ECDSASignature(derRepresentation: sig)
        XCTAssertTrue(verifier.isValidSignature(proof, for: Data(("DiveRelay/v1|" + nonce).utf8)))
        XCTAssertFalse(verifier.isValidSignature(proof, for: Data(("DiveRelay/v1|" + nonce + "\n").utf8)))
        XCTAssertThrowsError(try loaded.signature(nonce: nonce.uppercased()))
        XCTAssertThrowsError(try loaded.signature(nonce: "abc"))
    }

    func testDeviceKeychainRoundTrip() throws {
        let store = DeviceStore(account: UUID().uuidString)
        defer { try? store.forget() }
        let pair = try XCTUnwrap(Pairing("https://10.1.1.2:8443/#" + token + "." + String(repeating: "a", count: 64)))
        XCTAssertThrowsError(try store.save(pair))
        XCTAssertNil(try store.read())
        try store.save(pair.withoutToken())
        let saved = try XCTUnwrap(store.read())
        XCTAssertEqual(saved.pin?.sha256, pair.pin?.sha256)
        XCTAssertEqual(saved.greeting["publicKey"], pair.greeting["publicKey"])
        XCTAssertNil(saved.secret)
        let second = try XCTUnwrap(Pairing("https://other.example:8443/#" + token))
        try store.save(second.withoutToken())
        XCTAssertEqual(try store.read()?.name, "other.example")
        try store.forget()
        XCTAssertNil(try store.read())
    }

    func testSkydiveCommandsFailClosed() {
        var commands = SkydiveCommands()
        XCTAssertNil(commands.issue(.open, at: 0))
        commands.observe(nil, beacon: 1, now: 1)
        commands.observe(NSNumber(value: 1), beacon: 2, now: 2)
        XCTAssertFalse(commands.enabled)
        commands.observe(true, beacon: 3, now: 3)
        XCTAssertTrue(commands.enabled)
        XCTAssertNil(commands.issue(.open, at: 3.31))
        commands.observe(true, beacon: 4, now: 4)
        let request = commands.issue(.open, at: 4.01)
        XCTAssertEqual(request?["beacon"] as? UInt32, 4)
        XCTAssertEqual(request?["action"] as? String, "open")
        XCTAssertNil(commands.issue(.listen, at: 4.02))
        XCTAssertNil(commands.receipt(["type":"skydive","action":"listen","ok":true,"message":"wrong"]))
        XCTAssertNil(commands.receipt(["type":"skydive","action":"open","ok":1,"message":"not a boolean"]))
        let rejected = commands.receipt(["type":"skydive","action":"open","ok":false,"message":"blocked"])
        XCTAssertEqual(rejected?.0, false)
        XCTAssertEqual(rejected?.1, "blocked")
        XCTAssertNil(commands.receipt(["type":"skydive","action":"open","ok":true,"message":"duplicate"]))
        commands.observe(false, beacon: 5, now: 5)
        commands.observe(true, beacon: 3, now: 5)
        XCTAssertNil(commands.issue(.end, at: 5))
        commands.observe(true, beacon: 6, now: 6)
        XCTAssertNotNil(commands.issue(.end, at: 6))
        XCTAssertTrue(commands.check(15))
        XCTAssertFalse(commands.enabled)
        XCTAssertNil(commands.pending)
        XCTAssertNil(commands.receipt(["type":"skydive","action":"end","ok":true,"message":"late"]))
    }

    func testAudioCompatibility() {
        XCTAssertEqual(AudioMode.from(["mode":"blackhole"]), .blackhole)
        XCTAssertEqual(AudioMode.from(["mode":"blackhole","mic":"mobile"]), .mobile)
        XCTAssertEqual(AudioMode.from(["mode":"mobile"]), .mobile)
        XCTAssertEqual(AudioMode.from(["mode":"off","mic":"mobile"]), .off)
        XCTAssertEqual(AudioMode.from(["mode":"meter","mic":"mobile"]), .meter)
    }

    func testWireFormatAndCropLimits() {
        var packet = Data()
        packet.appendWord(0x01020304)
        XCTAssertEqual(Array(packet), [1, 2, 3, 4])
        XCTAssertEqual(packet.word(0), 0x01020304)
        let maxZoom = Crop(x: -1, y: 2, zoom: 8)
        XCTAssertEqual(maxZoom.x, 0.125)
        XCTAssertEqual(maxZoom.y, 0.875)
        XCTAssertEqual(maxZoom.zoom, 4)
        XCTAssertEqual(Crop(x: 0, y: 2, zoom: 0), .full)
    }

    func testAudioResampling() throws {
        for rate in [44_100.0, 48_000.0] {
            let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
            let audio = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 2048))
            audio.frameLength = 2048
            let samples = try XCTUnwrap(audio.floatChannelData?[0])
            for i in 0..<2048 { samples[i] = 0.25 }
            let complete = expectation(description: "Four 10 ms packets at \(rate) Hz")
            complete.expectedFulfillmentCount = 4
            complete.assertForOverFulfill = true
            let packer = try XCTUnwrap(AudioPacker(source: format) { pcm, _ in
                XCTAssertEqual(pcm.count, 960)
                let center = pcm.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 480, as: Int16.self) }
                XCTAssertEqual(Double(center), 8192, accuracy: 8)
                complete.fulfill()
            })
            packer.push(audio.frameLength, audio.audioBufferList)
            wait(for: [complete], timeout: 1)
        }
    }

    @MainActor
    func testMissingAndInvalidIDR() {
        let surface = VideoSurface()
        let decoder = VideoDecoder(renderer: surface.display.sampleBufferRenderer)
        XCTAssertFalse(decoder.consume(Data()))
        XCTAssertFalse(decoder.consume(Data(repeating: 0, count: 50)))
        XCTAssertFalse(decoder.consume(Data([0,0,0,1,0,0,0,0,1,0,0,0,1,5])))
        XCTAssertEqual(decoder.frames, 0)
    }

    #if targetEnvironment(simulator) && DEBUG
    private func fixtureLink() async throws -> Pairing {
        // The optional test server binds to loopback and emits synthetic media only.
        let origin = "http://127.0.0.1:18861"
        var health = URLRequest(url: URL(string: origin + "/fixture")!)
        health.timeoutInterval = 1
        guard let (data, _) = try? await URLSession.shared.data(for: health),
              String(decoding: data, as: UTF8.self) == "diverelay-test" else {
            throw XCTSkip("Run Tests/fixture.py to include the media integration test")
        }
        return try XCTUnwrap(Pairing(origin + "/#" + token))
    }

    func testPinnedLANTrust() async throws {
        _ = try await fixtureLink()
        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:18861/certificate"))
        let (der, response) = try await URLSession.shared.data(from: url)
        let leaf = try XCTUnwrap(SecCertificateCreateWithData(nil, der as CFData))
        let host = "192.168.7.21"
        let digest = SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined()
        let serverPin = try XCTUnwrap((response as? HTTPURLResponse)?.value(forHTTPHeaderField: "X-Leaf-Digest"))
        XCTAssertEqual(serverPin, digest)
        func trust() throws -> SecTrust {
            var trust: SecTrust?
            let policy = SecPolicyCreateSSL(true, host as CFString)
            XCTAssertEqual(SecTrustCreateWithCertificates(leaf, policy, &trust), errSecSuccess)
            return try XCTUnwrap(trust)
        }
        func pin(_ ip: String, _ digest: String) throws -> LANPin {
            try XCTUnwrap(Pairing("https://\(ip):8443/#\(token).\(digest)")?.pin)
        }
        let correct = try pin(host, serverPin)
        XCTAssertTrue(correct.verify(try trust(), host: host, port: 8443))
        XCTAssertFalse(correct.verify(try trust(), host: host, port: 8444))
        XCTAssertFalse(correct.verify(try trust(), host: "192.168.7.22", port: 8443))
        let mismatch = try pin("192.168.7.22", digest)
        XCTAssertFalse(mismatch.verify(try trust(), host: "192.168.7.22", port: 8443))
        let wrong = try pin(host, String(repeating: "0", count: 64))
        XCTAssertFalse(wrong.verify(try trust(), host: host, port: 8443))
        if #available(iOS 18, *) {
            let start = try XCTUnwrap(SecCertificateCopyNotValidBeforeDate(leaf)) as Date
            let end = try XCTUnwrap(SecCertificateCopyNotValidAfterDate(leaf)) as Date
            for date in [start.addingTimeInterval(-1), end.addingTimeInterval(1)] {
                XCTAssertFalse(correct.verify(try trust(), host: host, port: 8443, date: date))
            }
        }
        XCTAssertFalse(SecTrustEvaluateWithError(try trust(), nil))
    }

    @MainActor
    func testLockNotificationAndBareClose() async throws {
        let source = try await fixtureLink()
        for scenario in ["L", "D", "C", "A"] {
            let pair = try XCTUnwrap(Pairing(source.origin + "/#" + String(repeating: scenario, count: 32)))
            let surface = VideoSurface()
            let relay = Relay(surface.display.sampleBufferRenderer)
            defer { relay.close() }
            var stopped = false
            var observedFrames = 0
            relay.ended = { _ in stopped = true }
            relay.feedback = { observedFrames = $0.frames }
            relay.open(pair)
            for _ in 0..<60 {
                if stopped { break }
                try await Task.sleep(for: .milliseconds(50))
            }
            XCTAssertTrue(stopped, scenario)
            let state = try XCTUnwrap(relay.macLock, scenario)
            XCTAssertEqual(state.sharing, scenario == "C" ? nil : scenario != "D", scenario)
            XCTAssertEqual(state.tailnet, scenario == "C" ? nil : true, scenario)
            XCTAssertFalse(relay.retryable)
            XCTAssertEqual(observedFrames, scenario == "A" ? 5 : 0)
        }
    }

    @MainActor
    func testActiveLockDropsPlayerUntilUserChecks() async throws {
        let source = try await fixtureLink()
        let pair = try XCTUnwrap(Pairing(source.origin + "/#" + String(repeating: "A", count: 32)))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let controller = try XCTUnwrap(scene.windows.first?.rootViewController as? RelayController)
        let testStore = DeviceStore(account: UUID().uuidString)
        let original = controller.store
        controller.store = testStore
        defer {
            controller.disconnect("测试已结束")
            try? testStore.forget()
            controller.store = original
        }
        let root = try XCTUnwrap(controller.view)
        func collect(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(collect) }
        let views = collect(root)
        let surface = try XCTUnwrap(views.compactMap { $0 as? VideoSurface }.first)
        let player = try XCTUnwrap(surface.superview)
        let controls = views.compactMap { $0 as? UIButton }
        controller.connect(pair)
        for _ in 0..<60 {
            if player.isHidden { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(player.isHidden)
        XCTAssertNil(surface.superview)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        let recheck = try XCTUnwrap(controls.first { $0.configuration?.title == tr("检查并重连") })
        XCTAssertFalse(recheck.isHidden)
        controller.suspend()
        controller.background()
        controller.resume()
        try await Task.sleep(for: .milliseconds(1300))
        XCTAssertTrue(player.isHidden)
        recheck.sendActions(for: .touchUpInside)
        for _ in 0..<50 {
            if !player.isHidden && (player.subviews.first as? VideoSurface)?.display.sampleBufferRenderer.status == .rendering {
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(player.isHidden)
        XCTAssertEqual((player.subviews.first as? VideoSurface)?.display.sampleBufferRenderer.status, .rendering)
    }

    @MainActor
    func testUnrecognizedResumeStops() async throws {
        let newDevice = try await fixtureLink().withoutToken()
        let surface = VideoSurface()
        let relay = Relay(surface.display.sampleBufferRenderer)
        var ended = false
        var ready = false
        relay.ready = { _, _ in ready = true }
        relay.ended = { _ in ended = true }
        relay.open(newDevice)
        defer { relay.close() }
        for _ in 0..<40 {
            if ended { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(ended)
        XCTAssertFalse(ready)
        XCTAssertFalse(relay.retryable, "A rejected credential must not keep retrying")
    }

    @MainActor
    func testSyntheticSkydiveActions() async throws {
        let pairing = try await fixtureLink()
        let surface = VideoSurface()
        let relay = Relay(surface.display.sampleBufferRenderer)
        defer { relay.close() }
        var available = false
        var replies: [(Bool,String)] = []
        relay.skydiveAvailable = { available = $0 }
        relay.skydiveResult = { replies.append(($0, $1)) }
        relay.open(pairing)
        for _ in 0..<50 {
            if available { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(available)
        XCTAssertTrue(replies.isEmpty)
        for (index, action) in SkydiveAction.allCases.enumerated() {
            relay.request(action)
            for _ in 0..<30 {
                if replies.count > index { break }
                try await Task.sleep(for: .milliseconds(50))
            }
            XCTAssertEqual(replies.count, index + 1)
            XCTAssertEqual(replies.last?.0, action != .listen)
            XCTAssertEqual(replies.last?.1, "mock " + action.rawValue)
        }
    }

    @MainActor
    func testInterruptedPlaybackWaitsInLandscapeForManualResume() async throws {
        let fixture = try await fixtureLink()
        let pair = try XCTUnwrap(Pairing(fixture.origin + "/#" + String(repeating: "R", count: 32)))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let controller = try XCTUnwrap(scene.windows.first?.rootViewController as? RelayController)
        let original = controller.store
        controller.store = DeviceStore(account: UUID().uuidString)
        defer {
            controller.disconnect("done")
            try? controller.store.forget()
            controller.store = original
        }
        let root = try XCTUnwrap(controller.view)
        func collect(_ v:UIView) -> [UIView] { [v] + v.subviews.flatMap(collect) }
        let views = collect(root)
        let buttons = views.compactMap { $0 as? UIButton }
        let home = try XCTUnwrap(root.subviews.compactMap { $0 as? UIScrollView }.first)
        let first = try XCTUnwrap(views.compactMap { $0 as? VideoSurface }.first)
        let stage = try XCTUnwrap(first.superview)
        let reconnect = try XCTUnwrap(buttons.first { $0.configuration?.title == tr("重新连接") })
        let shade = try XCTUnwrap(reconnect.superview?.superview)
        let rotate = try XCTUnwrap(buttons.first { $0.accessibilityLabel == tr("切换横竖屏") })
        controller.connect(pair, once:true)
        for _ in 0..<50 where !home.isHidden { try await Task.sleep(for:.milliseconds(80)) }
        XCTAssertTrue(home.isHidden)
        rotate.sendActions(for:.touchUpInside)
        root.layoutIfNeeded()
        let size = stage.bounds.size
        XCTAssertGreaterThan(size.width,size.height)
        for _ in 0..<60 where shade.isHidden { try await Task.sleep(for:.milliseconds(80)) }
        XCTAssertFalse(shade.isHidden)
        XCTAssertTrue(first.superview === stage && home.isHidden)
        XCTAssertTrue(controller.supportedInterfaceOrientations.contains(.landscapeRight))
        try await Task.sleep(for:.milliseconds(1250))
        XCTAssertTrue(reconnect.isEnabled && !shade.isHidden && home.isHidden)
        reconnect.sendActions(for:.touchUpInside)
        XCTAssertFalse(reconnect.isEnabled)
        XCTAssertTrue(first.superview === stage)
        for _ in 0..<65 where !shade.isHidden { try await Task.sleep(for:.milliseconds(80)) }
        XCTAssertTrue(shade.isHidden && home.isHidden)
        XCTAssertNil(first.superview)
        XCTAssertEqual(stage.bounds.size,size)
    }

    @MainActor
    func testPlayerControls() async throws {
        let pairing = try await fixtureLink()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let controller = try XCTUnwrap(scene.windows.first?.rootViewController as? RelayController)
        let testStore = DeviceStore(account: UUID().uuidString)
        let original = controller.store
        controller.store = testStore
        defer { try? testStore.forget(); controller.store = original }
        let root = try XCTUnwrap(controller.view)
        func collect(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(collect) }
        let views = collect(root)
        let surface = try XCTUnwrap(views.compactMap { $0 as? VideoSurface }.first)
        let disconnect = try XCTUnwrap(views.compactMap { $0 as? UIButton }.first { $0.configuration?.title == tr("断开") })
        let rotate = try XCTUnwrap(views.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == tr("切换横竖屏") })
        let stage = try XCTUnwrap(surface.superview)
        let remote = try XCTUnwrap(views.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == tr("Skydive 操作") })
        XCTAssertTrue(remote.isHidden)
        let home = try XCTUnwrap(root.subviews.compactMap { $0 as? UIScrollView }.first)
        XCTAssertEqual(controller.supportedInterfaceOrientations, .portrait)
        controller.connect(pairing)
        XCTAssertFalse(home.isHidden, "Keep home on top until a frame is ready")
        XCTAssertFalse(controller.prefersStatusBarHidden)
        XCTAssertTrue(views.compactMap { $0 as? UIButton }.contains { !$0.isHidden && $0.configuration?.title == tr("取消连接") })
        defer { controller.disconnect("测试已结束") }
        for _ in 0..<50 {
            if home.isHidden && !remote.isHidden && surface.display.sampleBufferRenderer.status == .rendering { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(home.isHidden)
        XCTAssertTrue(controller.supportedInterfaceOrientations.contains(.landscapeRight))
        XCTAssertFalse(stage.isHidden)
        XCTAssertFalse(remote.isHidden)
        XCTAssertEqual(remote.menu?.children.map { $0.title }, [tr("打开 Skydive"), tr("开始监听"), tr("结束监听")])
        XCTAssertEqual(surface.display.videoGravity, .resizeAspect)
        XCTAssertEqual(surface.display.sampleBufferRenderer.status, .rendering)
        let before = stage.bounds.size
        rotate.sendActions(for: .touchUpInside)
        root.layoutIfNeeded()
        XCTAssertEqual(stage.bounds.width, before.height)
        XCTAssertEqual(stage.bounds.height, before.width)
        try await Task.sleep(for: .milliseconds(300))
        let mic = try XCTUnwrap(stage.subviews.compactMap { $0 as? UIButton }.first)
        XCTAssertTrue(disconnect.superview?.isHidden == true)
        XCTAssertTrue(rotate.superview?.isHidden == true)
        XCTAssertFalse(mic.isHidden)
        XCTAssertEqual(mic.center.x, stage.bounds.midX, accuracy: 1)
        XCTAssertEqual(stage.bounds.maxY - mic.frame.maxY, max(16, root.safeAreaInsets.right), accuracy: 1)
        XCTAssertFalse(try XCTUnwrap(rotate.superview).frame.intersects(mic.frame))
        XCTAssertEqual(try testStore.read()?.greeting["publicKey"], pairing.greeting["publicKey"])
        controller.suspend()
        controller.background()
        XCTAssertTrue(stage.isHidden)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        XCTAssertNil(surface.superview)
        XCTAssertNil(remote.menu)
        XCTAssertTrue(remote.isHidden)
        let freshSurface = try XCTUnwrap(stage.subviews.compactMap { $0 as? VideoSurface }.first)
        XCTAssertFalse(surface === freshSurface)
        controller.resume()
        for _ in 0..<50 {
            if !stage.isHidden && freshSurface.display.sampleBufferRenderer.status == .rendering { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(stage.isHidden)
        XCTAssertEqual(freshSurface.display.sampleBufferRenderer.status, .rendering)
        disconnect.sendActions(for: .touchUpInside)
        XCTAssertFalse(home.isHidden)
        XCTAssertEqual(controller.supportedInterfaceOrientations, .portrait)
        XCTAssertTrue(stage.isHidden)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        let buttons = collect(root).compactMap { $0 as? UIButton }
        let more = try XCTUnwrap(buttons.first { $0.accessibilityLabel == tr("更多选项") })
        let connect = try XCTUnwrap(buttons.first { $0.configuration?.title == tr("连接 Mac") })
        let forget = try XCTUnwrap(buttons.first { $0.configuration?.title == tr("忘记此 Mac") })
        let scan = try XCTUnwrap(buttons.first { $0.configuration?.title == tr("扫码更换 Mac") })
        let photo = try XCTUnwrap(buttons.first { $0.configuration?.title == tr("从相册识别") })
        XCTAssertFalse(connect.isHidden)
        XCTAssertTrue(photo.superview?.isHidden == true)
        XCTAssertTrue(forget.isHidden && scan.isHidden)
        more.sendActions(for: .touchUpInside)
        XCTAssertFalse(forget.isHidden || scan.isHidden)
        XCTAssertTrue(photo.superview?.isHidden == false)
        more.sendActions(for: .touchUpInside)
        XCTAssertTrue(forget.isHidden && scan.isHidden)
        controller.background()
        controller.resume()
        try await Task.sleep(for: .milliseconds(1200))
        XCTAssertTrue(stage.isHidden, "A manual disconnect must not auto-resume")
    }

    @MainActor
    func testLoopback() async throws {
        guard #available(iOS 17.4, *) else { throw XCTSkip("Display status requires iOS 17.4 or later") }
        let pairing = try await fixtureLink()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let view = try XCTUnwrap(scene.windows.first?.rootViewController?.view)
        let surface = VideoSurface(frame: view.bounds)
        view.addSubview(surface)
        let relay = Relay(surface.display.sampleBufferRenderer)
        defer {
            relay.close()
            surface.removeFromSuperview()
        }
        var began = false
        var gotAudio = false
        var ready = false
        var failed = false
        relay.ended = { _ in failed = true }
        relay.feedback = { result in
            if !began {
                began = true
                relay.view(Crop(x: 0.6, y: 0.4, zoom: 2))
                relay.begin(1)
            }
            if result.volume > 0, !gotAudio {
                gotAudio = true
                relay.release()
            }
            if !gotAudio {
                relay.transmit(Data(repeating: 0x38, count: 960), for: 1,
                               captured: ProcessInfo.processInfo.systemUptime)
            }
            if result.frames > 65 && result.size == (640, 360) && result.mode == .meter {
                ready = true
            }
        }
        relay.open(pairing)
        for _ in 0..<80 {
            if failed || (ready && gotAudio && surface.display.isReadyForDisplay) { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(failed)
        XCTAssertTrue(gotAudio, "No receipt for synthetic PCM")
        XCTAssertTrue(ready, "Expected at least 65 frames through ACK and heartbeat windows")
        XCTAssertTrue(surface.display.isReadyForDisplay, "No H.264 frame reached the display layer")
    }
    #endif
}
