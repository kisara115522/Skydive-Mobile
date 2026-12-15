import Foundation

@main struct PermissionReturnTest {
    static func main() {
        let domain="test.permission."+UUID().uuidString
        let prefs=UserDefaults(suiteName:domain)!
        defer {prefs.removePersistentDomain(forName:domain)}
        let now=Date()
        precondition(PermissionReturn.pending(in:prefs)==nil)
        for page in [0,2,4] {
            PermissionReturn(kind:.screen,page:page,requested:now).save(in:prefs)
            precondition(PermissionReturn.pending(in:prefs,now:now.addingTimeInterval(4))?.page==page)
            precondition(PermissionReturn.pending(in:prefs,now:now.addingTimeInterval(120))==nil)
            precondition(PermissionReturn.pending(in:prefs,now:now.addingTimeInterval(-1))==nil)
            PermissionReturn.clear(in:prefs)
            precondition(PermissionReturn.pending(in:prefs)==nil)
        }
        PermissionReturn(kind:.accessibility,page:2,requested:now).save(in:prefs)
        precondition(PermissionReturn.pending(in:prefs)?.kind == .accessibility)
        PermissionReturn(kind:.screen,page:9,requested:now).save(in:prefs)
        precondition(PermissionReturn.pending(in:prefs)==nil)
        print("PASS permission page restoration, expiry, explicit close and invalid page")
    }
}
