import Foundation

struct Pairing {
    let request: URLRequest
    let secret: String
    let name: String

    init?(_ raw: String) {
        let link = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard link.utf8.count <= 2048, var parts = URLComponents(string: link),
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.path == "/" || parts.path.isEmpty, parts.query == nil,
              let token = parts.fragment, token.range(of: "^[a-zA-Z0-9_-]{32}$", options: .regularExpression) != nil,
              let port = parts.port, (1024...65535).contains(port) else { return nil }

        var valid = parts.scheme == "https"
        #if targetEnvironment(simulator) && DEBUG
        if parts.scheme == "http", host == "127.0.0.1" { valid = true }
        #endif
        guard valid else { return nil }

        parts.fragment = nil
        parts.path = ""
        guard let origin = parts.string else { return nil }
        parts.scheme = parts.scheme == "https" ? "wss" : "ws"
        parts.path = "/stream"
        guard let url = parts.url else { return nil }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue(origin, forHTTPHeaderField: "Origin")
        self.request = request
        secret = token
        name = host
    }
}

extension Data {
    func word(_ offset: Int) -> UInt32 {
        withUnsafeBytes { UInt32(bigEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
    }

    mutating func appendWord(_ n: UInt32) {
        var big = n.bigEndian
        Swift.withUnsafeBytes(of: &big) { append(contentsOf: $0) }
    }
}

struct Crop: Equatable {
    let x: Double
    let y: Double
    let zoom: Double
    static let full = Crop(x: 0.5, y: 0.5, zoom: 1)

    init(x: Double, y: Double, zoom: Double) {
        self.zoom = max(1, min(4, zoom))
        let margin = 0.5 / self.zoom
        self.x = min(1 - margin, max(margin, x))
        self.y = min(1 - margin, max(margin, y))
    }
}
