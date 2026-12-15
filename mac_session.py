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


def backing_layout(points, sizes):
    """Physical rectangles for two edge-aligned monitors at different scales.

    A common origin/edge must be unambiguous. The viewer will use this
    alternative only when the entire reported framebuffer fits exactly.
    """
    if len(points) != 2 or len(sizes) != 2:
        return []
    result = [[0, 0, w, h] for w, h in sizes]
    if any(w <= 0 or h <= 0 for w, h in sizes):
        return []
    for i, (x, y, w, h) in enumerate(points):
        if w * sizes[i][1] != h * sizes[i][0]:
            return []
    for axis in (0, 1):
        cross = 1-axis
        extent, height = axis+2, cross+2
        first, second = sorted(range(2), key=lambda i: points[i][axis])
        a, b = points[first], points[second]
        if a[axis]+a[extent] != b[axis]:
            continue
        top = a[cross] == b[cross]
        bottom = a[cross]+a[height] == b[cross]+b[height]
        if top == bottom:
            continue
        result[second][axis] = result[first][extent]
        if bottom:
            maximum = max(row[height] for row in result)
            for row in result:
                row[cross] = maximum-row[height]
        return result
    return []


def display_layout(selected, *, backing=None):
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
        layout = relative_displays(screens, target)
        if backing is not None and len(screens) == len(layout) == 2:
            from ctypes import c_size_t
            cg.CGDisplayCopyDisplayMode.argtypes = [c_uint32]
            cg.CGDisplayCopyDisplayMode.restype = c_void_p
            cg.CGDisplayModeRelease.argtypes = [c_void_p]
            cg.CGDisplayModeRelease.restype = None
            pixels = (cg.CGDisplayModeGetPixelWidth, cg.CGDisplayModeGetPixelHeight)
            for get in pixels:
                get.argtypes, get.restype = [c_void_p], c_size_t
            sizes = []
            for screen in [target, *[d for d in screens if d != target]]:
                mode = cg.CGDisplayCopyDisplayMode(screen)
                if not mode:
                    return layout
                try:
                    sizes.append(tuple(get(mode) for get in pixels))
                finally:
                    cg.CGDisplayModeRelease(mode)
            physical = backing_layout(layout, sizes)
            if physical and physical != layout:
                backing.extend(physical)
        return layout
    except (OSError, AttributeError, ValueError, TypeError):
        return []
