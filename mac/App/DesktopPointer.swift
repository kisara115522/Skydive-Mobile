import CoreGraphics
import Foundation
import Dispatch

/// One drag on the host's main actor. Preallocate the release before posting a
/// press so cancellation also works if a later event cannot be constructed.
@MainActor
final class DesktopPointer {
    enum Action:String {case move, click, down, drag, up, cancel}

    private let post:(CGEvent)->Void
    private var release:CGEvent?
    private var watchdog:Task<Void,Never>?
    var dragging:Bool {release != nil}

    init(post:@escaping(CGEvent)->Void) {self.post=post}

    static func point(in bounds:CGRect, x:Double, y:Double) -> CGPoint? {
        guard !bounds.isEmpty, (0...1).contains(x), (0...1).contains(y) else {return nil}
        return CGPoint(x:min(bounds.maxX-1,bounds.minX+x*bounds.width),
                       y:min(bounds.maxY-1,bounds.minY+y*bounds.height))
    }

    private func renew() {
        watchdog?.cancel()
        // Independent of the helper's timeout, including if its pipe stalls.
        watchdog=Task { [weak self] in
            do {try await Task.sleep(nanoseconds:550_000_000)} catch {return}
            guard !Task.isCancelled else {return}
            self?.cancel()
        }
    }

    func cancel() {
        watchdog?.cancel()
        watchdog=nil
        guard let up=release else {return}
        release=nil
        up.timestamp=DispatchTime.now().uptimeNanoseconds
        post(up)
    }

    func send(_ action:Action, at point:CGPoint) -> Bool {
        func event(_ kind:CGEventType)->CGEvent? {
            let e=CGEvent(mouseEventSource:nil,mouseType:kind,mouseCursorPosition:point,mouseButton:.left)
            e?.flags=[]
            return e
        }

        switch action {
        case .move:
            guard !dragging else {return true}
            guard let move=event(.mouseMoved) else {return false}
            post(move)
        case .click, .down:
            guard !dragging else {return true}
            guard let down=event(.leftMouseDown), let up=event(.leftMouseUp) else {return false}
            release=up
            post(down)
            if action == .click {cancel()} else {renew()}
        case .drag, .up:
            // A delayed packet after timeout can never start a new drag.
            guard let up=release else {return true}
            if up.location != point {
                guard let drag=event(.leftMouseDragged) else {cancel();return false}
                drag.setIntegerValueField(.mouseEventDeltaX,value:Int64((point.x-up.location.x).rounded()))
                drag.setIntegerValueField(.mouseEventDeltaY,value:Int64((point.y-up.location.y).rounded()))
                up.location=point
                post(drag)
            }
            if action == .up {cancel()} else {renew()}
        case .cancel:
            cancel()
        }
        return true
    }
}
