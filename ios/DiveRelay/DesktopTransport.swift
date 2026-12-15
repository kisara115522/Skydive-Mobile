import Darwin
import Foundation
import Network

/// Issued only after a signed, resumed session receives explicit lock and
/// screen-sharing flags. A bare close, a scanned link, or stale UI is not enough.
struct DesktopGrant: Equatable {
    let screen: SavedScreen
    let peer: String
    private let issuedAt=ProcessInfo.processInfo.systemUptime

    func fresh(at now: Double = ProcessInfo.processInfo.systemUptime) -> Bool {
        (0..<120).contains(now-issuedAt)
    }

    func stillLocked(_ lock:MacLock?, saved:Pairing?) -> Bool {
        lock?.sharing == true && lock?.tailnet == true && lock?.peer == peer && matches(saved)
    }
    private let publicKey: String
    private let origin: String

    init?(signed: Pairing, saved: Pairing?, lock: MacLock?) {
        guard let peer=lock?.peer, case .ipv4 = TailnetRoute.address(peer),
              let saved, signed.secret == nil, saved.secret == nil,
              lock?.sharing == true, lock?.tailnet == true,
              signed.origin == saved.origin,
              let key = signed.greeting["publicKey"], saved.greeting["publicKey"] == key,
              let screen = SavedScreen(saved, lock: lock) else { return nil }
        self.peer = peer
        self.screen = screen
        self.publicKey = key
        self.origin = saved.origin
    }

    func matches(_ saved: Pairing?) -> Bool {
        guard let saved, saved.origin == origin else { return false }
        return SavedScreen(saved, lock: nil) == screen && saved.greeting["publicKey"] == publicKey
    }
}

/// Resolve once, validate the entire answer, then connect to the numeric
/// address. The offline viewer never supplies a host, port or redirect.
enum TailnetRoute {
    static let port: NWEndpoint.Port = 5900

    static func address(_ text: String) -> NWEndpoint.Host? {
        if let ip = IPv4Address(text) {
            let octets = ip.rawValue
            guard octets[0] == 100, (64...127).contains(octets[1]) else { return nil }
            return .ipv4(ip)
        }
        if let ip = IPv6Address(text),
           ip.rawValue.starts(with: [0xfd, 0x7a, 0x11, 0x5c, 0xa1, 0xe0]) {
            return .ipv6(ip)
        }
        return nil
    }

    static func choose(_ answers: [String]) -> NWEndpoint.Host? {
        let validated = answers.compactMap(address)
        guard !answers.isEmpty, answers.count == validated.count else { return nil }
        return validated.first { if case .ipv4 = $0 { return true }; return false } ?? validated.first
    }

    static func matches(_ endpoint: NWEndpoint, expected: NWEndpoint.Host) -> Bool {
        guard case let .hostPort(host, port) = endpoint, port == Self.port else { return false }
        switch (host, expected) {
        case (.ipv4(let actual), .ipv4(let desired)): return actual.rawValue == desired.rawValue
        case (.ipv6(let actual), .ipv6(let desired)): return actual.rawValue == desired.rawValue
        default: return false
        }
    }

    static func resolve(_ grant: DesktopGrant) -> NWEndpoint.Host? {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_protocol = IPPROTO_TCP
        var head: UnsafeMutablePointer<addrinfo>?
        // A trailing dot prevents search suffixes from changing the destination.
        guard getaddrinfo(grant.screen.host + ".", nil, &hints, &head) == 0, let head else { return nil }
        defer { freeaddrinfo(head) }
        var results: [String] = []
        var cursor: UnsafeMutablePointer<addrinfo>? = head
        while let record = cursor?.pointee {
            var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard let address = record.ai_addr,
                  getnameinfo(address, record.ai_addrlen, &buffer, socklen_t(buffer.count),
                              nil, 0, NI_NUMERICHOST) == 0 else { return nil }
            results.append(String(cString: buffer))
            cursor = record.ai_next
        }
        guard let peer=choose(results),peer==address(grant.peer) else {return nil}
        return peer
    }
}

@MainActor
protocol DesktopTransport: AnyObject {
    func connect(_ grant: DesktopGrant, statusChanged: @escaping (String) -> Void, ready: @escaping () -> Void, failed: @escaping () -> Void)
    func read(_ receive: @escaping (Data) -> Void)
    func write(_ data: Data)
    func stop()
}

// The paired host only receives device proofs and status acknowledgements.
// macOS Screen Sharing stays on its own validated private endpoint.
private final class DesktopRedirectPolicy: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session:URLSession, task:URLSessionTask,
                    willPerformHTTPRedirection response:HTTPURLResponse, newRequest request:URLRequest,
                    completionHandler:@escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

@MainActor
final class DesktopTCP: DesktopTransport {
    private let identity: Pairing
    private var statusSession: URLSession?
    private var watchTask: Task<Void,Never>?
    private var timeout: Task<Void,Never>?
    private var connection: NWConnection?
    private var failure: (() -> Void)?
    private var reading = false
    private var queued = 0
    private var writes = 0
    private var started = false

    init(identity:Pairing) {self.identity=identity}

    func connect(_ grant: DesktopGrant, statusChanged: @escaping (String) -> Void, ready: @escaping () -> Void, failed: @escaping () -> Void) {
        guard !started else {return}
        started=true
        failure=failed
        guard grant.fresh(), grant.matches(identity), identity.secret==nil, identity.pin==nil,
              var endpoint=identity.request.url, endpoint.scheme=="wss" else {fail();return}
        endpoint.deleteLastPathComponent()
        endpoint.appendPathComponent("desktop-status")
        var request=identity.request
        request.url=endpoint
        let settings=URLSessionConfiguration.ephemeral
        settings.httpCookieStorage=nil
        settings.urlCredentialStorage=nil
        settings.urlCache=nil
        settings.timeoutIntervalForRequest=10
        let session=URLSession(configuration:settings,delegate:DesktopRedirectPolicy(),delegateQueue:nil)
        statusSession=session
        let socket=session.webSocketTask(with:request)
        socket.maximumMessageSize=2048
        socket.resume()
        watchTask=Task { [weak self,identity] in
            do {
                func message() async throws -> [String:Any] {
                    guard case .string(let text)=try await socket.receive(),
                          let fields=try JSONSerialization.jsonObject(with:Data(text.utf8)) as? [String:Any]
                    else {throw URLError(.badServerResponse)}
                    return fields
                }
                func send(_ fields:[String:String]) async throws {
                    let data=try JSONSerialization.data(withJSONObject:fields)
                    try await socket.send(.string(String(decoding:data,as:UTF8.self)))
                }
                try await send(identity.greeting)
                let challenge=try await message()
                guard challenge["type"] as? String=="challenge",
                      let nonce=challenge["nonce"] as? String else {throw URLError(.badServerResponse)}
                try await send(["type":"proof","signature":try identity.signature(nonce:nonce)])
                var sequence=0
                while !Task.isCancelled {
                    let status=try await message()
                    guard status["type"] as? String=="desktop",
                          status["tailnetIPv4"] as? String==grant.peer,
                          status["sequence"] as? Int==sequence+1,
                          self?.failure != nil else {throw URLError(.badServerResponse)}
                    sequence+=1
                    self?.renewTimeout()
                    try await socket.send(.string("ack:\(sequence)"))
                    if let value=status["locked"] as? NSNumber, CFGetTypeID(value)==CFBooleanGetTypeID() {
                        var update:[String:Any]=["locked":value.boolValue]
                        if let displays=status["displays"] as? [[Int]] {update["displays"]=displays}
                        if let physical=status["pixelDisplays"] as? [[Int]] {update["pixelDisplays"]=physical}
                        let data=try JSONSerialization.data(withJSONObject:update)
                        statusChanged("status:"+String(decoding:data,as:UTF8.self))
                    }
                    if sequence==1 {self?.openDesktop(grant,ready:ready)}
                }
            } catch {self?.fail()}
        }
    }

    private func renewTimeout() {
        timeout?.cancel()
        timeout=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(4))} catch {return}
            self?.fail()
        }
    }

    private func openDesktop(_ grant:DesktopGrant,ready:@escaping ()->Void) {
        Task { [weak self] in
            let target = await Task.detached(priority: .userInitiated) { TailnetRoute.resolve(grant) }.value
            guard let self, failure != nil else { return }
            guard let target else { fail(); return }
            let options = NWProtocolTCP.Options()
            options.noDelay = true
            options.connectionTimeout = 8
            options.enableKeepalive = true
            options.keepaliveIdle = 8
            options.keepaliveInterval = 3
            options.keepaliveCount = 2
            let parameters = NWParameters(tls: nil, tcp: options)
            parameters.preferNoProxies = true
            let socket = NWConnection(host: target, port: TailnetRoute.port, using: parameters)
            connection = socket
            socket.stateUpdateHandler = { [weak self, weak socket] state in
                MainActor.assumeIsolated {
                    guard let self, let socket, self.connection === socket else { return }
                    switch state {
                    case .ready:
                        guard let endpoint = socket.currentPath?.remoteEndpoint,
                              TailnetRoute.matches(endpoint, expected: target) else {
                            self.fail()
                            return
                        }
                        ready()
                    case .failed, .cancelled, .waiting: self.fail()
                    default: break
                    }
                }
            }
            socket.viabilityUpdateHandler = { [weak self] viable in
                MainActor.assumeIsolated {
                    if !viable, self?.connection?.state == .ready { self?.fail() }
                }
            }
            socket.start(queue: .main)
        }
    }

    func read(_ receive: @escaping (Data) -> Void) {
        guard let socket = connection, !reading else { fail(); return }
        reading = true
        socket.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, error in
            MainActor.assumeIsolated {
                guard let self, self.failure != nil else { return }
                self.reading = false
                guard error == nil, !done, let data, !data.isEmpty else { self.fail(); return }
                receive(data)
            }
        }
    }

    func write(_ data: Data) {
        guard let socket = connection, !data.isEmpty, data.count <= 65_536,
              writes < 64, queued + data.count <= 262_144 else { fail(); return }
        let size = data.count
        writes += 1
        queued += size
        socket.send(content: data, completion: .contentProcessed { [weak self] error in
            MainActor.assumeIsolated {
                guard let self, self.failure != nil else { return }
                self.writes -= 1
                self.queued -= size
                if error != nil { self.fail() }
            }
        })
    }

    private func fail() {
        let action = failure
        stop()
        action?()
    }

    func stop() {
        failure = nil
        watchTask?.cancel()
        watchTask=nil
        timeout?.cancel()
        timeout=nil
        statusSession?.invalidateAndCancel()
        statusSession=nil
        connection?.stateUpdateHandler = nil
        connection?.viabilityUpdateHandler = nil
        connection?.forceCancel()
        connection = nil
        queued = 0
        writes = 0
        reading = false
    }
}
