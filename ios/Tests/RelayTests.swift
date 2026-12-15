import XCTest
import AVFoundation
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

    @MainActor
    func testPlayerControls() async throws {
        let pairing = try await fixtureLink()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let controller = try XCTUnwrap(scene.windows.first?.rootViewController as? RelayController)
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
        disconnect.sendActions(for: .touchUpInside)
        XCTAssertTrue(stage.isHidden)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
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
