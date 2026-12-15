import Foundation
import CryptoKit
import Security

private func directIPv4(_ host:String) -> Bool {
    let parts=host.split(separator:".",omittingEmptySubsequences:false).compactMap { UInt8($0) }
    return parts.count==4 && parts.map(String.init).joined(separator:".")==host &&
           parts[0]==100 && (64...127).contains(parts[1])
}

/// A pin is valid for one exact private IPv4 origin, not for the app or device.
struct LANPin {
    let host: String
    let port: Int
    let sha256: String

    fileprivate init?(host: String, port: Int, digest: Substring) {
        let octets = host.split(separator: ".", omittingEmptySubsequences: false)
        let address = octets.compactMap { UInt8($0) }
        guard address.count == 4, address.map(String.init).joined(separator: ".") == host,
              directIPv4(host) || address[0] == 10 || (address[0] == 172 && (16...31).contains(address[1])) ||
                  (address[0] == 192 && address[1] == 168),
              digest.utf8.count == 64, digest.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
        else { return nil }
        self.host = host
        self.port = port
        self.sha256 = String(digest)
    }

    func verify(_ trust: SecTrust, host: String, port: Int, date: Date = Date()) -> Bool {
        guard self.host == host, self.port == port,
              SecTrustSetNetworkFetchAllowed(trust, false) == errSecSuccess,
              let certificates = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = certificates.first else { return false }
        let der = SecCertificateCopyData(leaf) as Data
        let observed = SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined()
        guard observed == sha256 else { return false }

        if #available(iOS 18.0, *) {
            guard let start = SecCertificateCopyNotValidBeforeDate(leaf),
                  let end = SecCertificateCopyNotValidAfterDate(leaf),
                  (start as Date) <= date, date <= (end as Date) else { return false }
        }
        // Restrict this challenge to the pinned leaf. Apple's TLS policy still
        // checks server authentication, validity and the exact IP subjectAltName.
        guard SecTrustSetPolicies(trust, SecPolicyCreateSSL(true, host as CFString)) == errSecSuccess,
              SecTrustSetVerifyDate(trust, date as CFDate) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust, [leaf] as CFArray) == errSecSuccess,
              SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess else { return false }
        return SecTrustEvaluateWithError(trust, nil)
    }
}

struct Pairing {
    let request: URLRequest
    let secret: String?
    let name: String
    let pin: LANPin?
    let origin: String
    private let key: P256.Signing.PrivateKey

    init?(_ raw: String) {
        let link = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard link.utf8.count <= 2048, var parts = URLComponents(string: link),
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.path == "/" || parts.path.isEmpty, parts.query == nil,
              let fragment = parts.percentEncodedFragment,
              let port = parts.port, (1024...65535).contains(port) else { return nil }

        let fields = fragment.split(separator: ".", omittingEmptySubsequences: false)
        guard let first = fields.first, first.utf8.count == 32,
              first.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) ||
                                     (48...57).contains($0) || $0 == 95 || $0 == 45 }) else { return nil }
        guard fields.count == 1 || fields.count == 2 else { return nil }
        if fields.count == 2, link != "https://\(host):\(port)/#\(fragment)" { return nil }
        parts.fragment = nil
        parts.path = ""
        guard let base = parts.string else { return nil }
        self.init(origin: base, digest: fields.count == 2 ? String(fields[1]) : nil,
                  key: P256.Signing.PrivateKey(), secret: String(first))
    }

    private init?(origin: String, digest: String?, key: P256.Signing.PrivateKey, secret: String?) {
        guard var parts = URLComponents(string: origin),
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.path.isEmpty, parts.query == nil, parts.fragment == nil,
              let port = parts.port, (1024...65535).contains(port) else { return nil }
        if let digest {
            guard parts.scheme == "https", origin == "https://\(host):\(port)",
                  let lan = LANPin(host: host, port: port, digest: digest[...]) else { return nil }
            pin = lan
        } else {
            guard !directIPv4(host) else {return nil}
            pin = nil
        }
        var valid = parts.scheme == "https"
        #if targetEnvironment(simulator) && DEBUG
        if parts.scheme == "http", host == "127.0.0.1" { valid = true }
        #endif
        guard valid else { return nil }

        parts.scheme = parts.scheme == "https" ? "wss" : "ws"
        parts.path = "/stream"
        guard let url = parts.url else { return nil }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue(origin, forHTTPHeaderField: "Origin")
        self.request = request
        self.secret = secret
        self.origin = origin
        self.key = key
        name = host
    }

    var greeting: [String: String] {
        var message = ["publicKey": key.publicKey.x963Representation.base64EncodedString()]
        if let secret {
            message["type"] = "enroll"
            message["token"] = secret
        } else {
            message["type"] = "resume"
        }
        return message
    }

    func signature(nonce: String) throws -> String {
        guard nonce.utf8.count == 64,
              nonce.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else {
            throw PairingError.invalid
        }
        let payload = Data(("DiveRelay/v1|" + nonce).utf8)
        return try key.signature(for: payload).derRepresentation.base64EncodedString()
    }

    // The enrollment token never leaves the first handshake.
    func withoutToken() -> Pairing {
        Pairing(origin: origin, digest: pin?.sha256, key: key, secret: nil)!
    }

    private struct Record: Codable {
        let origin: String
        let pin: String?
        let privateKey: Data
    }

    func serialized() throws -> Data {
        guard secret == nil else { throw PairingError.invalid }
        return try JSONEncoder().encode(Record(origin: origin, pin: pin?.sha256, privateKey: key.rawRepresentation))
    }

    init(record: Data) throws {
        let item = try JSONDecoder().decode(Record.self, from: record)
        let key = try P256.Signing.PrivateKey(rawRepresentation: item.privateKey)
        guard let pairing = Pairing(origin: item.origin, digest: item.pin, key: key, secret: nil) else {
            throw PairingError.invalid
        }
        self = pairing
    }
}

enum PairingError: Error { case invalid, keychain(OSStatus) }

/// One host per installation. A single Keychain item keeps the endpoint, TLS
/// pin and signing key in sync if the app is interrupted while replacing it.
struct DeviceStore {
    let account: String

    init(account: String = "remembered-mac.v1") {
        self.account = account
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "io.github.kisara115522.DiveRelay.pairing",
         kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: false]
    }

    func read() throws -> Pairing? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw PairingError.keychain(status) }
        return try Pairing(record: data)
    }

    func save(_ pairing: Pairing) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: try pairing.serialized(),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(attributes) { _, new in new }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw PairingError.keychain(status) }
    }

    func forget() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw PairingError.keychain(status) }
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
