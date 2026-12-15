import Foundation

// Persist just enough UI state to survive the system's "Quit & Reopen".
struct PermissionReturn {
    enum Kind: String { case screen, accessibility, localNetwork }
    let kind: Kind
    let page: Int
    let requested: Date
    static let key="permissionReturn"

    func save(in defaults: UserDefaults = .standard) {
        defaults.set(["kind":kind.rawValue, "page":page, "requested":requested],forKey:Self.key)
    }

    static func pending(in defaults: UserDefaults = .standard, now: Date = Date()) -> Self? {
        guard let info=defaults.dictionary(forKey:key),
              let raw=info["kind"] as? String, let kind=Kind(rawValue:raw),
              let page=info["page"] as? Int, (0...4).contains(page),
              let date=info["requested"] as? Date, (0..<120).contains(now.timeIntervalSince(date))
        else {return nil}
        return Self(kind:kind,page:page,requested:date)
    }

    static func clear(in defaults: UserDefaults = .standard) {defaults.removeObject(forKey:key)}
}
