import CoreGraphics
import Carbon.HIToolbox

/// The wire protocol selects a named command. It never supplies key codes or modifiers.
enum VoiceShortcut {
    case listen, end

    init?(action: String) {
        switch action {
        case "listen", "shortcut": self = .listen  // Earlier clients have a separate ⌥ Space item.
        case "end": self = .end
        default: return nil
        }
    }

    var receipt: String {
        switch self {
        case .listen: return "已发送 ⌥ 空格，请确认 Skydive 已开始监听。"
        case .end: return "已发送 ⇧⌘.，请确认 Skydive 已停止监听。"
        }
    }

    func send(post: (CGEvent) -> Void) -> Bool {
        let key = CGKeyCode(self == .listen ? kVK_Space : kVK_ANSI_Period)
        let modifiers: CGEventFlags = self == .listen ? .maskAlternate : [.maskShift, .maskCommand]
        guard let down=CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:true),
              let up=CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:false) else {return false}
        down.flags=modifiers
        up.flags=modifiers
        post(down)
        post(up)
        return true
    }
}
