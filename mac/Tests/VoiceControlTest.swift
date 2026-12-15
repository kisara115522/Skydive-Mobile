import CoreGraphics

@main struct VoiceControlTest {
    static func main() {
        for (action,key,flags) in [
            ("listen",Int64(49),CGEventFlags.maskAlternate),
            ("shortcut",49,.maskAlternate),
            ("end",47,[.maskCommand,.maskShift])
        ] {
            let shortcut=VoiceShortcut(action:action)!
            var events:[CGEvent]=[]
            precondition(shortcut.send {events.append($0)})
            precondition(events.map(\.type)==[.keyDown,.keyUp])
            for event in events {
                precondition(event.getIntegerValueField(.keyboardEventKeycode)==key)
                precondition(event.flags==flags)
                precondition(event.getIntegerValueField(.keyboardEventAutorepeat)==0)
            }
            precondition(shortcut.receipt.contains(action=="end" ? "⇧⌘." : "⌥ 空格"))
        }
        for action in ["open","key","stop","end ","","action","49","cmd+shift+."] {
            precondition(VoiceShortcut(action:action)==nil)
        }
        print("PASS fixed listen/end events, legacy alias and no free-form key input. No events posted.")
    }
}
