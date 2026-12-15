import Foundation

/// Information only. All destinations come from an already paired device in
/// the local Keychain. No URL, account or credentials are accepted on the wire.
struct MacLock: Equatable {
    let peer: String?
    let sharing: Bool?
    let tailnet: Bool?

    init(_ fields: [String: Any] = [:]) {
        func boolean(_ value: Any?) -> Bool? {
            guard let v = value as? NSNumber, CFGetTypeID(v) == CFBooleanGetTypeID() else { return nil }
            return v.boolValue
        }
        peer = fields["tailnetIPv4"] as? String
        sharing = boolean(fields["sharing"])
        tailnet = boolean(fields["tailnet"])
    }

    var description: String {
        if sharing == false { return tr("请先在 Mac 开启屏幕共享，仅允许自己的账户。") }
        if tailnet == false { return tr("请在 Mac 上登录，然后检查并重连。") }
        if sharing == true { return tr("画面和送音已停止。请登录 Mac 后重新连接。") }
        return tr("屏幕共享状态未知，请先在 Mac 上确认。")
    }
}

/// Screens opens a saved connection by name or hostname. A bare vnc:// URL
/// can select VNC password authentication instead of Mac User, so avoid it.
struct SavedScreen: Equatable {
    let host: String
    let url: URL

    init?(_ device: Pairing, lock: MacLock?) {
        guard device.secret == nil, device.pin == nil, lock?.tailnet != false,
              let port = device.request.url?.port, device.origin == "https://\(device.name):\(port)" else { return nil }
        let host = device.name.lowercased()
        let names = host.split(separator: ".", omittingEmptySubsequences: false)
        guard host.utf8.count <= 253, names.count == 4, names[2] == "ts", names[3] == "net",
              names.allSatisfy({ label in
                  !label.isEmpty && label.utf8.count <= 63 && label.first != "-" && label.last != "-" &&
                  label.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
              }),
              let url = URL(string: "screens://"+host), url.host == host else { return nil }
        self.host = host
        self.url = url
    }
}

/// A single recheck is allowed only after an explicit user action, a successful
/// system handoff, and a real background/foreground transition.
struct LoginReturn {
    private var destination: SavedScreen?
    private var opened = false
    private var left = false

    mutating func begin(_ destination: SavedScreen) {
        self = LoginReturn()
        self.destination = destination
    }

    mutating func didOpen(_ success: Bool) {
        guard success else { self = LoginReturn(); return }
        opened = true
    }

    mutating func didLeave() {
        if destination != nil { left = true }
    }

    mutating func consume(_ current: SavedScreen?) -> Bool {
        guard let destination, opened, left else { return false }
        self = LoginReturn()
        return current == destination
    }
}
