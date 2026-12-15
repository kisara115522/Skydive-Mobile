"""Read the current macOS console state. Never request a password or start a login server."""
from ctypes import CDLL, c_void_p, c_char_p, c_uint32, c_bool
from functools import lru_cache
import subprocess
import sys


class Console:
    def __init__(self):
        cg = CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
        cf = CDLL("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
        self.session = cg.CGSessionCopyCurrentDictionary
        self.session.restype = c_void_p
        self.session.argtypes = []
        self.value = cf.CFDictionaryGetValue
        self.value.argtypes = [c_void_p, c_void_p]
        self.value.restype = c_void_p
        self.equal = cf.CFEqual
        self.equal.argtypes = [c_void_p, c_void_p]
        self.equal.restype = c_bool
        self.release = cf.CFRelease
        self.release.argtypes = [c_void_p]
        self.release.restype = None
        make = cf.CFStringCreateWithCString
        make.argtypes = [c_void_p, c_char_p, c_uint32]
        make.restype = c_void_p
        # Process-lifetime constant keys. A missing lock flag is normal when unlocked.
        self.lock = make(None, b"CGSSessionScreenIsLocked", 0x08000100)
        self.console = make(None, b"kCGSSessionOnConsoleKey", 0x08000100)
        self.logged_in = make(None, b"kCGSessionLoginDoneKey", 0x08000100)
        self.yes = c_void_p.in_dll(cf, "kCFBooleanTrue")
        self.no = c_void_p.in_dll(cf, "kCFBooleanFalse")

    def locked(self):
        session = self.session()
        if not session:
            return True
        try:
            lock = self.value(session, self.lock)
            if lock and not self.equal(lock, self.no):
                return True
            for key in (self.console, self.logged_in):
                value = self.value(session, key)
                if not value or not self.equal(value, self.yes):
                    return True
            return False
        finally:
            self.release(session)


@lru_cache(maxsize=1)
def _console():
    return Console()


def is_locked():
    if sys.platform != "darwin":
        return True
    try:
        return _console().locked()
    except (AttributeError, OSError):
        return True


def sharing_enabled():
    # The presence of the local Apple service is a setup hint, not proof that
    # a given account can authenticate or that the tailnet permits the connection.
    try:
        result = subprocess.run(
            ["/bin/launchctl", "print", "system/com.apple.screensharing"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1, check=False)
        return result.returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def relative_displays(displays, selected):
    """Return rectangles in the combined desktop, preferred display first."""
    if selected not in displays or not 1 < len(displays) <= 8:
        return []
    rectangles = list(dict.fromkeys([displays[selected], *displays.values()]))
    if len(rectangles) < 2 or any(w <= 0 or h <= 0 for x, y, w, h in rectangles):
        return []
    left = min(r[0] for r in rectangles)
    top = min(r[1] for r in rectangles)
    return [[x-left, y-top, w, h] for x, y, w, h in rectangles]


def display_layout(selected):
    """Only geometry, no names, serials, window data or screen pixels."""
    if sys.platform != "darwin":
        return []
    from ctypes import POINTER, Structure, byref, c_double, c_int

    class Bounds(Structure):
        _fields_ = [(name, c_double) for name in ("x", "y", "w", "h")]

    try:
        cg = CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
        cg.CGGetActiveDisplayList.argtypes = [c_uint32, POINTER(c_uint32), POINTER(c_uint32)]
        cg.CGGetActiveDisplayList.restype = c_int
        cg.CGDisplayBounds.argtypes = [c_uint32]
        cg.CGDisplayBounds.restype = Bounds
        cg.CGMainDisplayID.restype = c_uint32
        ids, count = (c_uint32 * 9)(), c_uint32()
        if cg.CGGetActiveDisplayList(len(ids), ids, byref(count)) != 0:
            return []
        target = cg.CGMainDisplayID() if selected == "main" else int(selected)
        screens = {}
        for display in ids[:count.value]:
            b = cg.CGDisplayBounds(display)
            screens[display] = tuple(round(n) for n in (b.x, b.y, b.w, b.h))
        return relative_displays(screens, target)
    except (OSError, AttributeError, ValueError, TypeError):
        return []
