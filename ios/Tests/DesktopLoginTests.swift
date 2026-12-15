import XCTest
import Network
import WebKit
@testable import DiveRelay

final class DesktopLoginTests: XCTestCase {
    private func enrolled(_ host: String = "example.taildemo.ts.net") throws -> Pairing {
        try XCTUnwrap(Pairing("https://\(host):8443/#" + String(repeating: "a", count: 32))).withoutToken()
    }

    private var locked: MacLock { MacLock(["sharing":true, "tailnet":true, "tailnetIPv4":"100.65.0.2"]) }

    func testGrantRequiresAuthenticatedLockAndSameStoredIdentity() throws {
        let device = try enrolled()
        let grant = try XCTUnwrap(DesktopGrant(signed: device, saved: device, lock: locked))
        XCTAssertTrue(grant.matches(device))
        XCTAssertTrue(grant.fresh())
        XCTAssertFalse(grant.fresh(at:ProcessInfo.processInfo.systemUptime+121))
        XCTAssertTrue(grant.stillLocked(locked,saved:device))
        XCTAssertFalse(grant.stillLocked(nil,saved:device))
        XCTAssertFalse(grant.stillLocked(locked,saved:nil))
        XCTAssertFalse(grant.stillLocked(MacLock(["sharing":true,"tailnet":true,"tailnetIPv4":"100.65.0.3"]),saved:device))
        XCTAssertFalse(grant.matches(try enrolled()))
        XCTAssertNil(DesktopGrant(signed: device, saved: nil, lock: locked))
        XCTAssertNil(DesktopGrant(signed: device, saved: try enrolled(), lock: locked))
        let initial = try XCTUnwrap(Pairing("https://example.taildemo.ts.net:8443/#" + String(repeating: "z", count: 32)))
        XCTAssertNil(DesktopGrant(signed: initial, saved: initial.withoutToken(), lock: locked))
        for invalid in [MacLock(["sharing":true,"tailnet":true]),MacLock(), MacLock(["sharing":true]), MacLock(["sharing":false,"tailnet":true]),
                        MacLock(["sharing":true,"tailnet":false]), MacLock(["sharing":1,"tailnet":true])] {
            XCTAssertNil(DesktopGrant(signed: device, saved: device, lock: invalid))
        }
        for host in ["192.168.1.10", "example.test", "device.tailtest.ts.net.bad-domain.org"] {
            let hostDevice = try enrolled(host)
            XCTAssertNil(DesktopGrant(signed: hostDevice, saved: hostDevice, lock: locked))
        }
    }

    func testTailnetOnlyRoute() {
        XCTAssertEqual(TailnetRoute.port.rawValue, 5900)
        for value in ["100.64.0.1", "100.127.255.254", "fd7a:115c:a1e0::6"] {
            XCTAssertNotNil(TailnetRoute.choose([value]))
        }
        for value in ["", "100.63.255.254", "100.128.0.1", "127.0.0.1", "8.8.8.8", "::1",
                      "fd7a:115c:a1e1::7", "192.168.1.3", "::ffff:100.68.0.3", "example.taildemo.ts.net"] {
            XCTAssertNil(TailnetRoute.choose([value]))
            XCTAssertNil(TailnetRoute.choose([value, "100.65.0.2"]))
        }
        XCTAssertNil(TailnetRoute.choose([]))
        let chosen = NWEndpoint.Host("100.68.7.23")
        XCTAssertTrue(TailnetRoute.matches(.hostPort(host: chosen, port: 5900), expected: chosen))
        XCTAssertFalse(TailnetRoute.matches(.hostPort(host: chosen, port: 5901), expected: chosen))
        XCTAssertFalse(TailnetRoute.matches(.hostPort(host: "100.68.7.24", port: 5900), expected: chosen))
        XCTAssertFalse(TailnetRoute.matches(.hostPort(host: "login.example", port: 5900), expected: chosen))
    }

    @MainActor
    func testOfflineViewerStopsAtMacUserPrompt() async throws {
        let device = try enrolled()
        let grant = try XCTUnwrap(DesktopGrant(signed: device, saved: device, lock: locked))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let parent = try XCTUnwrap(scene.windows.first?.rootViewController?.view)
        let pipe = FakeDesktop(30)
        let viewer = DesktopViewer(grant: grant, transport: pipe)
        viewer.frame = parent.bounds
        parent.addSubview(viewer)
        defer { viewer.stop("done", notify: false) }
        var closed = 0
        viewer.start(resume: { XCTFail("Unexpected handoff") }, closed: { _ in closed += 1 })
        for _ in 0..<130 {
            if pipe.writes >= 2 || pipe.closed { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(viewer.state, .negotiating)
        let page = try XCTUnwrap(viewer.subviews.compactMap { $0 as? WKWebView }.first)
        XCTAssertFalse(page.configuration.websiteDataStore.isPersistent)
        XCTAssertFalse(page.configuration.preferences.javaScriptCanOpenWindowsAutomatically)
        let localPrompt = try await page.evaluateJavaScript(
            "window.isSecureContext && !!window.crypto?.subtle && !document.getElementById('login').hidden")
        XCTAssertEqual(localPrompt as? Bool, true)
        XCTAssertEqual(pipe.writes, 2, "Only the version and Apple security selection are allowed before user input")
        XCTAssertEqual(closed, 0)
        viewer.stop("test stop")
        viewer.stop("test stop")
        XCTAssertTrue(pipe.closed)
        XCTAssertEqual(closed, 1)
        XCTAssertNil(viewer.superview)
    }

    @MainActor
    func testOfflineViewerRejectsWeakModesWithoutCredentials() async throws {
        let device = try enrolled()
        let grant = try XCTUnwrap(DesktopGrant(signed: device, saved: device, lock: locked))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let parent = try XCTUnwrap(scene.windows.first?.rootViewController?.view)
        for mode: UInt8 in [1, 2] {
            let pipe = FakeDesktop(mode)
            let viewer = DesktopViewer(grant: grant, transport: pipe)
            viewer.frame = parent.bounds
            parent.addSubview(viewer)
            defer { viewer.stop("done", notify: false) }
            var final = ""
            viewer.start(resume: { XCTFail("Unexpected handoff") }, closed: { final = $0 })
            for _ in 0..<140 {
                if viewer.state == .closed { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            XCTAssertEqual(viewer.state, .closed, "Component did not finish")
            XCTAssertEqual(pipe.connectionCount, 1, final)
            XCTAssertTrue(pipe.closed)
            XCTAssertEqual(pipe.writes, 1, "Only a version reply should have been sent")
            XCTAssertTrue((final.contains("认证方式") || final.contains("authentication")), final)
            XCTAssertNil(viewer.superview)
        }
    }
}

@MainActor
private final class FakeDesktop: DesktopTransport {
    var connectionCount = 0
    var writes = 0
    var closed = false
    private var packets: [Data]

    init(_ offeredType: UInt8) {
        packets = offeredType == 30
            ? [Data("RFB 003.889\n".utf8), Data([4,30,33,36,35])]
            : [Data("RFB 003.008\n".utf8), Data([1, offeredType])]
    }

    func connect(_ grant: DesktopGrant, statusChanged: @escaping (String) -> Void, ready: @escaping () -> Void, failed: @escaping () -> Void) {
        connectionCount += 1
        ready()
    }

    func read(_ receive: @escaping (Data) -> Void) {
        guard !packets.isEmpty else { return }
        let bytes = packets.removeFirst()
        DispatchQueue.main.async { receive(bytes) }
    }

    func write(_ data: Data) { writes += 1 }
    func stop() { closed = true }
}
