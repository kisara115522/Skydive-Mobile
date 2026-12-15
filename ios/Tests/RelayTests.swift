import XCTest
import AVFoundation
import Security
import CryptoKit
@testable import DiveRelay

final class RelayTests: XCTestCase {
    private let token = String(repeating: "x", count: 32)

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
        for host in ["10.1.2.3", "192.168.11.8", "172.16.0.1", "172.31.255.2"] {
            let pair = try XCTUnwrap(Pairing("https://\(host):8443/#\(fragment)"))
            XCTAssertEqual(pair.pin?.sha256, digest)
            XCTAssertEqual(pair.secret, token)
            XCTAssertEqual(pair.request.url?.absoluteString, "wss://\(host):8443/stream")
            XCTAssertEqual(pair.request.value(forHTTPHeaderField: "Origin"), "https://\(host):8443")
        }
        for invalid in ["127.0.0.1", "192.0.2.1", "172.15.1.1", "172.32.1.1", "169.254.1.2",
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
        let disconnect = try XCTUnwrap(views.compactMap { $0 as? UIButton }.first { $0.configuration?.title == "断开" })
        let rotate = try XCTUnwrap(views.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == "切换横竖屏" })
        let stage = try XCTUnwrap(surface.superview)
        controller.connect(pairing)
        defer { controller.disconnect("测试已结束") }
        for _ in 0..<50 {
            if surface.display.sampleBufferRenderer.status == .rendering { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(stage.isHidden)
        XCTAssertEqual(surface.display.videoGravity, .resizeAspect)
        XCTAssertEqual(surface.display.sampleBufferRenderer.status, .rendering)
        let before = stage.bounds.size
        rotate.sendActions(for: .touchUpInside)
        root.layoutIfNeeded()
        XCTAssertEqual(stage.bounds.width, before.height)
        XCTAssertEqual(stage.bounds.height, before.width)
        XCTAssertEqual(try testStore.read()?.greeting["publicKey"], pairing.greeting["publicKey"])
        controller.suspend()
        controller.background()
        XCTAssertTrue(stage.isHidden)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        XCTAssertNil(surface.superview)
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
        XCTAssertTrue(stage.isHidden)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        let buttons = collect(root).compactMap { $0 as? UIButton }
        let more = try XCTUnwrap(buttons.first { $0.accessibilityLabel == "更多选项" })
        let connect = try XCTUnwrap(buttons.first { $0.configuration?.title == "连接 Mac" })
        let forget = try XCTUnwrap(buttons.first { $0.configuration?.title == "忘记此 Mac" })
        let scan = try XCTUnwrap(buttons.first { $0.configuration?.title == "扫码更换 Mac" })
        XCTAssertFalse(connect.isHidden)
        XCTAssertTrue(forget.isHidden && scan.isHidden)
        more.sendActions(for: .touchUpInside)
        XCTAssertFalse(forget.isHidden || scan.isHidden)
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
